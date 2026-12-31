using System.Diagnostics;
using System.Net.Sockets;
using System.Text.Json;
using System.Threading.Channels;

namespace Sofia.Discord;

internal sealed class DiscordRichPresenceService : IDisposable
{
    private static readonly TimeSpan[] Backoff =
        [TimeSpan.FromSeconds(2), TimeSpan.FromSeconds(5), TimeSpan.FromSeconds(15), TimeSpan.FromSeconds(30)];
    private readonly object _gate = new();
    private readonly Channel<bool> _wake = Channel.CreateBounded<bool>(new BoundedChannelOptions(1)
    {
        FullMode = BoundedChannelFullMode.DropWrite,
        SingleReader = true,
    });
    private readonly CancellationTokenSource _cancel = new();
    private readonly Action<string> _log;
    private readonly Func<string, Action<string>, CancellationToken, Task<DiscordIpcClient?>> _connect;
    private readonly Task _worker;
    private readonly long _started = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
    private DiscordRpcConfig _config;
    private DiscordPresenceSnapshot _snapshot = new(PresenceMode.Menu, "Neighborhood", "hood_neighborhood");
    private int? _tier;
    private int? _lastSim;
    private bool _shutdown;
    private CancellationTokenSource? _connectionAttempt;

    internal DiscordRichPresenceService(DiscordRpcConfig config, Action<string> log,
        Func<string, Action<string>, CancellationToken, Task<DiscordIpcClient?>>? connect = null)
    {
        _config = config;
        _log = log;
        _connect = connect ?? ((id, debug, token) => DiscordIpcClient.ConnectAsync(id, debug, token));
        _worker = Task.Run(RunAsync);
    }

    internal void Update(DiscordPresenceSnapshot snapshot, DiscordRpcConfig config)
    {
        lock (_gate)
        {
            if (_shutdown) return;
            if (snapshot.SimId != _lastSim)
            {
                _lastSim = snapshot.SimId;
                _tier = null;
            }
            _tier = snapshot.Mood is int mood ? DiscordPresenceFormatter.MoodTier(mood, _tier) : null;
            if (snapshot == _snapshot && config == _config) return;
            if (!config.Enabled || config.ApplicationId != _config.ApplicationId)
                _connectionAttempt?.Cancel();
            _snapshot = snapshot;
            _config = config;
        }
        _wake.Writer.TryWrite(true);
    }

    private void Debug(string message)
    {
        bool enabled;
        lock (_gate) enabled = _config.DebugLogging;
        if (enabled) _log($"Discord: {message}");
    }

    private async Task RunAsync()
    {
        DiscordIpcClient? client = null;
        CancellationTokenSource? readCancel = null;
        Task? reader = null;
        DiscordActivity? sent = null;
        DiscordPresenceSnapshot? sentSnapshot = null;
        DiscordRpcConfig? sentConfig = null;
        string? connectedApplicationId = null;
        int failures = 0;
        long lastSent = 0;
        var token = _cancel.Token;
        async Task DisconnectAsync(bool clear)
        {
            if (client is not null && clear)
            {
                using var timeout = new CancellationTokenSource(TimeSpan.FromMilliseconds(350));
                try { await client.SendActivityAsync(null, timeout.Token).ConfigureAwait(false); }
                catch (Exception error) when (error is IOException or SocketException or ObjectDisposedException or OperationCanceledException)
                { Debug($"Clear failed: {error.Message}"); }
            }
            readCancel?.Cancel();
            client?.Dispose();
            if (reader is not null)
            {
                try { await reader.ConfigureAwait(false); }
                catch (Exception error) when (error is IOException or SocketException or ObjectDisposedException or OperationCanceledException or JsonException)
                { Debug($"Disconnected: {error.Message}"); }
            }
            readCancel?.Dispose();
            readCancel = null;
            reader = null;
            client = null;
            connectedApplicationId = null;
            sent = null;
            sentSnapshot = null;
            sentConfig = null;
        }
        try
        {
            while (true)
            {
                DiscordRpcConfig config;
                DiscordPresenceSnapshot snapshot;
                int? tier;
                bool shutdown;
                lock (_gate)
                {
                    config = _config;
                    snapshot = _snapshot;
                    tier = _tier;
                    shutdown = _shutdown;
                }

                if (shutdown || !config.Enabled || (client is not null && connectedApplicationId != config.ApplicationId))
                {
                    await DisconnectAsync(clear: true).ConfigureAwait(false);
                    if (shutdown) return;
                    if (!config.Enabled) await WaitAsync(Timeout.InfiniteTimeSpan, token).ConfigureAwait(false);
                    continue;
                }

                if (reader is { IsCompleted: true })
                {
                    await DisconnectAsync(clear: false).ConfigureAwait(false);
                }

                if (client is null)
                {
                    using var attempt = CancellationTokenSource.CreateLinkedTokenSource(token);
                    lock (_gate)
                    {
                        if (_shutdown || !_config.Enabled || _config.ApplicationId != config.ApplicationId) continue;
                        _connectionAttempt = attempt;
                    }
                    try
                    {
                        client = await _connect(config.ApplicationId, Debug, attempt.Token).ConfigureAwait(false);
                    }
                    catch (OperationCanceledException) when (!token.IsCancellationRequested)
                    {
                        continue;
                    }
                    finally
                    {
                        lock (_gate)
                        {
                            if (_connectionAttempt == attempt) _connectionAttempt = null;
                        }
                    }
                    if (client is null)
                    {
                        await WaitAsync(Backoff[Math.Min(failures++, Backoff.Length - 1)], token).ConfigureAwait(false);
                        continue;
                    }
                    failures = 0;
                    connectedApplicationId = config.ApplicationId;
                    readCancel = CancellationTokenSource.CreateLinkedTokenSource(token);
                    reader = client.ReadLoopAsync(readCancel.Token);
                    _ = reader.ContinueWith(_ => _wake.Writer.TryWrite(true), CancellationToken.None,
                        TaskContinuationOptions.ExecuteSynchronously, TaskScheduler.Default);
                    continue;
                }

                DiscordActivity activity = DiscordPresenceFormatter.Format(snapshot, config, tier, _started);
                bool urgent = sentSnapshot is null || snapshot.Mode != sentSnapshot.Mode
                    || (snapshot.Emergency != PresenceEmergency.None && snapshot.Emergency != sentSnapshot.Emergency)
                    || (sentConfig?.ShowSimDetails == true && !config.ShowSimDetails);
                TimeSpan elapsed = lastSent == 0 ? TimeSpan.MaxValue : Stopwatch.GetElapsedTime(lastSent);
                TimeSpan delay = TimeSpan.FromSeconds(5) - elapsed;
                if (sent != activity && (urgent || delay <= TimeSpan.Zero))
                {
                    try
                    {
                        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(token);
                        timeout.CancelAfter(TimeSpan.FromSeconds(2));
                        await client.SendActivityAsync(activity, timeout.Token).ConfigureAwait(false);
                        sent = activity;
                        sentSnapshot = snapshot;
                        sentConfig = config;
                        lastSent = Stopwatch.GetTimestamp();
                    }
                    catch (Exception error) when (error is IOException or SocketException or ObjectDisposedException or OperationCanceledException)
                    {
                        if (token.IsCancellationRequested) throw;
                        Debug($"Send failed: {error.Message}");
                        await DisconnectAsync(clear: false).ConfigureAwait(false);
                        await WaitAsync(Backoff[Math.Min(failures++, Backoff.Length - 1)], token).ConfigureAwait(false);
                        continue;
                    }
                }
                await WaitAsync(sent != activity && delay > TimeSpan.Zero ? delay : Timeout.InfiniteTimeSpan, token).ConfigureAwait(false);
            }
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { }
        catch (Exception error)
        {
            _log($"Discord presence stopped unexpectedly: {error}");
        }
        finally
        {
            await DisconnectAsync(clear: false).ConfigureAwait(false);
        }
    }

    private async Task WaitAsync(TimeSpan timeout, CancellationToken token)
    {
        using var wait = CancellationTokenSource.CreateLinkedTokenSource(token);
        if (timeout != Timeout.InfiniteTimeSpan) wait.CancelAfter(timeout);
        try { await _wake.Reader.ReadAsync(wait.Token).ConfigureAwait(false); }
        catch (OperationCanceledException) when (!token.IsCancellationRequested) { }
        while (_wake.Reader.TryRead(out _)) { }
    }

    public void Dispose()
    {
        lock (_gate)
        {
            if (_shutdown) return;
            _shutdown = true;
            _connectionAttempt?.Cancel();
        }
        _wake.Writer.TryWrite(true);
        if (!_worker.Wait(TimeSpan.FromMilliseconds(450)))
        {
            _cancel.Cancel();
            _ = _worker.ContinueWith(_ => _cancel.Dispose(), TaskScheduler.Default);
        }
        else _cancel.Dispose();
    }
}
