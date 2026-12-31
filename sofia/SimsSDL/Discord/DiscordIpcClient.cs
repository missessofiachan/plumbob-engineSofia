using System.Buffers.Binary;
using System.IO.Pipes;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text.Json;

namespace Sofia.Discord;

internal sealed class DiscordIpcClient : IDisposable
{
    private const int MaxFrame = 65536;
    private readonly Stream _stream;
    private readonly SemaphoreSlim _writeLock = new(1, 1);
    private readonly Action<string> _debug;

    private DiscordIpcClient(Stream stream, Action<string> debug)
    {
        _stream = stream;
        _debug = debug;
    }

    [DllImport("libc", EntryPoint = "getuid")]
    private static extern uint GetUid();

    internal static IReadOnlyList<string> SocketPaths()
    {
        var directories = new List<string>();
        void Add(string? directory)
        {
            if (!string.IsNullOrWhiteSpace(directory) && !directories.Contains(directory, StringComparer.Ordinal))
                directories.Add(directory);
        }
        string? runtime = Environment.GetEnvironmentVariable("XDG_RUNTIME_DIR");
        if (string.IsNullOrWhiteSpace(runtime)) runtime = $"/run/user/{GetUid()}";
        Add(runtime);
        Add(Path.Combine(runtime, "app", "com.discordapp.Discord"));
        Add(Path.Combine(runtime, "app", "dev.vencord.Vesktop"));
        Add(Path.Combine(runtime, "snap.discord"));
        Add(Environment.GetEnvironmentVariable("TMPDIR"));
        Add(Environment.GetEnvironmentVariable("TEMP"));
        Add("/tmp");
        return Enumerable.Range(0, 10)
            .SelectMany(index => directories.Select(directory => Path.Combine(directory, $"discord-ipc-{index}")))
            .ToArray();
    }

    internal static async Task<DiscordIpcClient?> ConnectAsync(string applicationId, Action<string> debug, CancellationToken token, IReadOnlyList<string>? socketPaths = null)
    {
        if (OperatingSystem.IsWindows())
        {
            for (int i = 0; i < 10; i++)
            {
                var pipe = new NamedPipeClientStream(".", $"discord-ipc-{i}", PipeDirection.InOut, PipeOptions.Asynchronous);
                try
                {
                    debug($"Trying named pipe discord-ipc-{i}");
                    await pipe.ConnectAsync(100, token).ConfigureAwait(false);
                    return await HandshakeAsync(pipe, applicationId, debug, token).ConfigureAwait(false);
                }
                catch (Exception error) when (error is IOException or TimeoutException or UnauthorizedAccessException)
                {
                    debug($"Pipe discord-ipc-{i}: {error.Message}");
                    pipe.Dispose();
                }
                catch (Exception error) when (error is OperationCanceledException or JsonException)
                {
                    pipe.Dispose();
                    if (error is OperationCanceledException) throw;
                    debug($"Pipe discord-ipc-{i}: {error.Message}");
                }
            }
        }
        else
        {
            foreach (string path in socketPaths ?? SocketPaths())
            {
                token.ThrowIfCancellationRequested();
                var socket = new Socket(AddressFamily.Unix, SocketType.Stream, ProtocolType.Unspecified);
                try
                {
                    debug($"Trying socket {path}");
                    await socket.ConnectAsync(new UnixDomainSocketEndPoint(path), token).ConfigureAwait(false);
                    return await HandshakeAsync(new NetworkStream(socket, ownsSocket: true), applicationId, debug, token).ConfigureAwait(false);
                }
                catch (Exception error) when (error is SocketException or IOException or UnauthorizedAccessException or ArgumentException or JsonException)
                {
                    debug($"Socket {path}: {error.Message}");
                    socket.Dispose();
                }
                catch (OperationCanceledException)
                {
                    socket.Dispose();
                    throw;
                }
            }
        }
        return null;
    }

    private static async Task<DiscordIpcClient> HandshakeAsync(Stream stream, string applicationId, Action<string> debug, CancellationToken token)
    {
        var client = new DiscordIpcClient(stream, debug);
        try
        {
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(token);
            timeout.CancelAfter(TimeSpan.FromSeconds(2));
            await client.WriteAsync(0, JsonSerializer.SerializeToUtf8Bytes(new { v = 1, client_id = applicationId }), timeout.Token).ConfigureAwait(false);
            var (opcode, payload) = await client.ReadAsync(timeout.Token).ConfigureAwait(false);
            using var response = JsonDocument.Parse(payload);
            if (opcode != 1 || !response.RootElement.TryGetProperty("evt", out var evt) || evt.GetString() != "READY")
                throw new IOException("Discord did not accept the IPC handshake.");
            debug("Discord IPC connected.");
            return client;
        }
        catch (OperationCanceledException) when (!token.IsCancellationRequested)
        {
            client.Dispose();
            throw new IOException("Discord IPC handshake timed out.");
        }
        catch
        {
            client.Dispose();
            throw;
        }
    }

    internal async Task SendActivityAsync(DiscordActivity? activity, CancellationToken token)
    {
        object? payload = activity is null ? null : new
        {
            details = activity.Details,
            state = activity.State,
            assets = new
            {
                large_image = activity.LargeImage, large_text = activity.LargeText,
                small_image = activity.SmallImage, small_text = activity.SmallText,
            },
            timestamps = activity.Start is long start ? new { start } : null,
        };
        byte[] json = JsonSerializer.SerializeToUtf8Bytes(new
        {
            cmd = "SET_ACTIVITY",
            args = new { pid = Environment.ProcessId, activity = payload },
            nonce = Guid.NewGuid().ToString("N"),
        }, new JsonSerializerOptions { DefaultIgnoreCondition = System.Text.Json.Serialization.JsonIgnoreCondition.WhenWritingNull });
        // Discord requires an explicit null activity when clearing presence.
        if (activity is null)
            json = JsonSerializer.SerializeToUtf8Bytes(new
            {
                cmd = "SET_ACTIVITY",
                args = new { pid = Environment.ProcessId, activity = (object?)null },
                nonce = Guid.NewGuid().ToString("N"),
            });
        _debug($"Sending {System.Text.Encoding.UTF8.GetString(json)}");
        await WriteAsync(1, json, token).ConfigureAwait(false);
    }

    internal async Task ReadLoopAsync(CancellationToken token)
    {
        while (true)
        {
            var (opcode, payload) = await ReadAsync(token).ConfigureAwait(false);
            if (opcode == 2) throw new IOException("Discord closed the IPC connection.");
            if (opcode == 3) await WriteAsync(4, payload, token).ConfigureAwait(false);
            else if (opcode == 1)
            {
                using var message = JsonDocument.Parse(payload);
                if (message.RootElement.TryGetProperty("evt", out var evt) && evt.ValueKind == JsonValueKind.String && evt.GetString() == "ERROR")
                    throw new IOException($"Discord IPC error: {message.RootElement}");
            }
            else if (opcode != 4) throw new IOException($"Unexpected Discord IPC opcode {opcode}.");
        }
    }

    private async Task<(int Opcode, byte[] Payload)> ReadAsync(CancellationToken token)
    {
        byte[] header = new byte[8];
        await _stream.ReadExactlyAsync(header, token).ConfigureAwait(false);
        int opcode = BinaryPrimitives.ReadInt32LittleEndian(header);
        int length = BinaryPrimitives.ReadInt32LittleEndian(header.AsSpan(4));
        if (length is < 0 or > MaxFrame) throw new IOException($"Invalid Discord IPC frame length: {length}.");
        byte[] payload = new byte[length];
        await _stream.ReadExactlyAsync(payload, token).ConfigureAwait(false);
        return (opcode, payload);
    }

    private async Task WriteAsync(int opcode, byte[] payload, CancellationToken token)
    {
        if (payload.Length > MaxFrame) throw new IOException("Discord IPC frame is too large.");
        byte[] header = new byte[8];
        BinaryPrimitives.WriteInt32LittleEndian(header, opcode);
        BinaryPrimitives.WriteInt32LittleEndian(header.AsSpan(4), payload.Length);
        await _writeLock.WaitAsync(token).ConfigureAwait(false);
        try
        {
            await _stream.WriteAsync(header, token).ConfigureAwait(false);
            await _stream.WriteAsync(payload, token).ConfigureAwait(false);
            await _stream.FlushAsync(token).ConfigureAwait(false);
        }
        finally { _writeLock.Release(); }
    }

    public void Dispose() => _stream.Dispose();
}
