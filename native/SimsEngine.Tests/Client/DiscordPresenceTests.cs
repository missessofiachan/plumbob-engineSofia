using System.Buffers.Binary;
using System.Diagnostics;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;
using SimsSDL;
using SimsSDL.UI;
using Sofia.Discord;

namespace SimsEngine.Tests.Client;

public sealed class DiscordPresenceTests
{
    [Fact]
    public void AssetKeysBecomePngUrlsOnlyWhenABaseUrlIsSet()
    {
        Assert.Equal("mode_cas", DiscordPresenceFormatter.Asset("mode_cas", ""));
        Assert.Equal("https://example.test/art/mode_cas.png",
            DiscordPresenceFormatter.Asset("mode_cas", "https://example.test/art"));
    }

    [Theory]
    [InlineData(-56, 0)]
    [InlineData(-55, 1)]
    [InlineData(-15, 2)]
    [InlineData(25, 3)]
    [InlineData(75, 4)]
    public void MoodThresholdsAndHysteresis(int mood, int expected)
    {
        Assert.Equal(expected, DiscordPresenceFormatter.MoodTier(mood, null));
        if (expected > 0)
        {
            Assert.Equal(expected - 1, DiscordPresenceFormatter.MoodTier(mood + 2, expected - 1));
            Assert.Equal(expected, DiscordPresenceFormatter.MoodTier(mood + 3, expected - 1));
            Assert.Equal(expected, DiscordPresenceFormatter.MoodTier(mood - 2, expected));
            Assert.Equal(expected - 1, DiscordPresenceFormatter.MoodTier(mood - 4, expected));
        }
    }

    [Theory]
    [InlineData(1, "plumbob_fire")]
    [InlineData(2, "plumbob_burglar")]
    [InlineData(3, "plumbob_grim")]
    public void EmergenciesOverrideMood(int emergencyValue, string asset)
    {
        var emergency = (PresenceEmergency)emergencyValue;
        var snapshot = new DiscordPresenceSnapshot(PresenceMode.Live, "Downtown", "hood_downtown", Mood: 80, Emergency: emergency);
        Assert.Equal(asset, DiscordPresenceFormatter.Format(snapshot, new(), 4, 1).SmallImage);
        Assert.Equal("plumbob_idle", DiscordPresenceFormatter.Format(snapshot, new() { ShowPlumbobMood = false }, 4, 1).SmallImage);
    }

    [Fact]
    public void MotivesAreFilteredAndPrioritized()
    {
        var needs = new Dictionary<string, int> { ["Hunger"] = -30, ["Energy"] = -80, ["Fun"] = -50, ["Unused"] = -99 };
        Assert.Equal("Energy & Fun", LiveController.LowestDiscordMotives(needs));
        var snapshot = new DiscordPresenceSnapshot(PresenceMode.Live, "Neighborhood", "hood_neighborhood", Mood: -60, LowestMotives: LiveController.LowestDiscordMotives(needs));
        Assert.Contains("Energy & Fun", DiscordPresenceFormatter.Format(snapshot, new(), 0, 1).SmallText);
    }

    [Theory]
    [InlineData("Paint", "Currently painting")]
    [InlineData("- Paint", "Currently painting")]
    [InlineData("Watch TV", "Currently watching TV")]
    [InlineData("Go to bed", "Currently going to bed")]
    [InlineData("Eating", "Currently eating")]
    [InlineData("Currently sleeping", "Currently sleeping")]
    [InlineData(null, "Currently living life")]
    public void LiveActionsUsePresentProgressiveText(string? action, string expected)
    {
        Assert.Equal(expected, DiscordPresenceFormatter.PresentDiscordAction(action));

        var snapshot = new DiscordPresenceSnapshot(PresenceMode.Live, "Downtown", "hood_downtown",
            SimName: "Sofia", Action: action);
        Assert.Equal($"Sofia — {expected}",
            DiscordPresenceFormatter.Format(snapshot, new() { ShowSimDetails = true }, null, 1).State);
    }

    [Fact]
    public void PrivacyAndUtf8Clamping()
    {
        var snapshot = new DiscordPresenceSnapshot(PresenceMode.Live, "Downtown", "hood_downtown",
            FamilyName: "SecretFamily", Funds: 20000, SimName: "SecretSim", Action: "SecretAction",
            Career: "SecretFamily career", LotAddress: "SecretLot", Mood: 80);
        var publicActivity = DiscordPresenceFormatter.Format(snapshot, new(), 4, 1);
        Assert.Contains("SecretSim", publicActivity.State);
        var privateActivity = DiscordPresenceFormatter.Format(snapshot, new() { ShowSimDetails = false }, 4, 1);
        string json = JsonSerializer.Serialize(privateActivity);
        Assert.DoesNotContain("Secret", json);
        Assert.DoesNotContain("20000", json);
        Assert.DoesNotContain("20,000", json);
        string longName = string.Concat(Enumerable.Repeat("😀é", 40)) + "\n";
        string clamped = DiscordPresenceFormatter.Clamp(longName, "fallback");
        Assert.InRange(Encoding.UTF8.GetByteCount(clamped), 2, 128);
        Assert.EndsWith("…", clamped);
        Assert.DoesNotContain('\uFFFD', clamped);
        Assert.DoesNotContain('\n', clamped);
    }

    [Fact]
    public void DiscordSettingsRoundTripWithLegacyDefaults()
    {
        var legacy = JsonSerializer.Deserialize<OriginalOptionsPanelOverlay.PlayOptionsState>("{}");
        Assert.True(legacy.Discord.Enabled);
        var changed = OriginalOptionsPanelOverlay.PlayOption.DiscordDetails.Toggled(legacy);
        var restored = JsonSerializer.Deserialize<OriginalOptionsPanelOverlay.PlayOptionsState>(JsonSerializer.Serialize(changed));
        Assert.False(restored.Discord.ShowSimDetails);
        Assert.True(restored.Discord.ShowPlumbobMood);
    }

    [Fact]
    public async Task IpcFramesPingThrottlePrivacyAndClear()
    {
        if (OperatingSystem.IsWindows()) return;
        string path = Path.Combine(Path.GetTempPath(), $"plumbob-rpc-{Guid.NewGuid():N}");
        using var listener = new Socket(AddressFamily.Unix, SocketType.Stream, ProtocolType.Unspecified);
        listener.Bind(new UnixDomainSocketEndPoint(path));
        listener.Listen(1);
        var config = new DiscordRpcConfig();
        using var service = new DiscordRichPresenceService(config, _ => { },
            (id, debug, token) => DiscordIpcClient.ConnectAsync(id, debug, token, [path]));
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
        try
        {
            using var socket = await listener.AcceptAsync(timeout.Token);
            using var stream = new NetworkStream(socket);
            var handshake = await ReadFrame(stream, timeout.Token);
            Assert.Equal(0, handshake.Opcode);
            Assert.Equal(config.ApplicationId, JsonDocument.Parse(handshake.Data).RootElement.GetProperty("client_id").GetString());
            await WriteFrame(stream, 1, """{"evt":"READY"}""", timeout.Token);
            var initial = await ReadFrame(stream, timeout.Token);
            Assert.Equal("SET_ACTIVITY", JsonDocument.Parse(initial.Data).RootElement.GetProperty("cmd").GetString());

            await WriteFrame(stream, 3, """{"ping":1}""", timeout.Token);
            var pong = await ReadFrame(stream, timeout.Token);
            Assert.Equal(4, pong.Opcode);
            Assert.Equal("""{"ping":1}""", Encoding.UTF8.GetString(pong.Data));

            var snapshot = new DiscordPresenceSnapshot(PresenceMode.Live, "Neighborhood", "hood_neighborhood",
                FamilyName: "Goth \"Family\"", SimName: "Bella\\Goth", Funds: 20000, Mood: 80);
            service.Update(snapshot, config);
            var live = await ReadFrame(stream, timeout.Token);
            using (var doc = JsonDocument.Parse(live.Data))
            {
                var activity = doc.RootElement.GetProperty("args").GetProperty("activity");
                Assert.Contains("Goth \"Family\"", activity.GetProperty("details").GetString());
                Assert.Contains("§20,000", activity.GetProperty("details").GetString());
                Assert.Contains("Bella\\Goth", activity.GetProperty("state").GetString());
            }
            var pending = ReadFrame(stream, timeout.Token);
            service.Update(snapshot with { Funds = 20001 }, config);
            service.Update(snapshot with { Funds = 20002 }, config);
            Assert.NotSame(pending, await Task.WhenAny(pending, Task.Delay(400, timeout.Token)));
            service.Update(snapshot with { Funds = 20002 }, config with { ShowSimDetails = false });
            var redacted = await pending;
            Assert.DoesNotContain("Goth", Encoding.UTF8.GetString(redacted.Data));
            Assert.DoesNotContain("20,002", Encoding.UTF8.GetString(redacted.Data));
            var delayed = ReadFrame(stream, timeout.Token);
            var throttle = Stopwatch.StartNew();
            service.Update(snapshot with { Funds = 20003 }, config);
            service.Update(snapshot with { Funds = 20004 }, config);
            Assert.NotSame(delayed, await Task.WhenAny(delayed, Task.Delay(4200, timeout.Token)));
            var changed = await delayed;
            Assert.True(throttle.Elapsed >= TimeSpan.FromSeconds(4.5));
            Assert.Contains("20,004", Encoding.UTF8.GetString(changed.Data));
            var clear = ReadFrame(stream, timeout.Token);
            service.Update(snapshot with { Funds = 20004 }, config);
            Assert.NotSame(clear, await Task.WhenAny(clear, Task.Delay(300, timeout.Token)));
            var watch = Stopwatch.StartNew();
            service.Update(snapshot, config with { Enabled = false });
            var cleared = await clear;
            Assert.True(watch.Elapsed < TimeSpan.FromMilliseconds(500));
            Assert.Equal(JsonValueKind.Null, JsonDocument.Parse(cleared.Data).RootElement.GetProperty("args").GetProperty("activity").ValueKind);
        }
        finally
        {
            File.Delete(path);
        }
    }

    [Fact]
    public async Task IpcReconnectsAndClearsOnShutdown()
    {
        if (OperatingSystem.IsWindows()) return;
        string path = Path.Combine(Path.GetTempPath(), $"plumbob-rpc-{Guid.NewGuid():N}");
        using var listener = new Socket(AddressFamily.Unix, SocketType.Stream, ProtocolType.Unspecified);
        listener.Bind(new UnixDomainSocketEndPoint(path));
        listener.Listen(2);
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(12));
        var service = new DiscordRichPresenceService(new(), _ => { },
            (id, debug, token) => DiscordIpcClient.ConnectAsync(id, debug, token, [path]));
        try
        {
            using (var first = await listener.AcceptAsync(timeout.Token))
            using (var stream = new NetworkStream(first))
            {
                await ReadFrame(stream, timeout.Token);
                await WriteFrame(stream, 1, """{"evt":"READY"}""", timeout.Token);
                await ReadFrame(stream, timeout.Token);
            }
            using var second = await listener.AcceptAsync(timeout.Token);
            using var nextStream = new NetworkStream(second);
            await ReadFrame(nextStream, timeout.Token);
            await WriteFrame(nextStream, 1, """{"evt":"READY"}""", timeout.Token);
            await ReadFrame(nextStream, timeout.Token);
            var clear = ReadFrame(nextStream, timeout.Token);
            var watch = Stopwatch.StartNew();
            service.Dispose();
            Assert.True(watch.Elapsed < TimeSpan.FromMilliseconds(500));
            var frame = await clear;
            Assert.Equal(JsonValueKind.Null, JsonDocument.Parse(frame.Data).RootElement.GetProperty("args").GetProperty("activity").ValueKind);
        }
        finally
        {
            service.Dispose();
            File.Delete(path);
        }
    }

    private static async Task<(int Opcode, byte[] Data)> ReadFrame(Stream stream, CancellationToken token)
    {
        byte[] header = new byte[8];
        await stream.ReadExactlyAsync(header, token);
        byte[] data = new byte[BinaryPrimitives.ReadInt32LittleEndian(header.AsSpan(4))];
        await stream.ReadExactlyAsync(data, token);
        return (BinaryPrimitives.ReadInt32LittleEndian(header), data);
    }

    private static async Task WriteFrame(Stream stream, int opcode, string json, CancellationToken token)
    {
        byte[] data = Encoding.UTF8.GetBytes(json);
        byte[] header = new byte[8];
        BinaryPrimitives.WriteInt32LittleEndian(header, opcode);
        BinaryPrimitives.WriteInt32LittleEndian(header.AsSpan(4), data.Length);
        await stream.WriteAsync(header, token);
        await stream.WriteAsync(data, token);
    }
}
