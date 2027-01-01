using System.Collections.Concurrent;
using System.Reflection;
using System.Text;
using System.Text.Json;
using DiscordRPC.IO;
using DiscordRPC.Logging;
using SimsEngine.Simulation;
using SimsSDL.Client;
using SimsSDL.Core;
using SimsSDL.UI;
using SimsSimulation;
using PlayOptions = SimsSDL.UI.OriginalOptionsPanelOverlay.PlayOptionsState;

namespace SimsEngine.Tests.Client;

[Collection("UI rendering")]
public sealed class DiscordPresenceTests : IDisposable
{
    public DiscordPresenceTests() => UiText.Activate(1);

    public void Dispose() => UiText.Activate(1);

    [Fact]
    public void DescribesTheMapTheFamilyAndBuilding()
    {
        Assert.Equal(new DiscordActivity("Viewing Pleasantville"),
            DiscordActivity.Map(DiscordActivity.Place(1, "Pleasantville")));
        Assert.Equal(new DiscordActivity("Viewing Downtown"),
            DiscordActivity.Map(DiscordActivity.Place(2, "Pleasantville")));
        Assert.Equal(new DiscordActivity("The Goth family", "Pleasantville", DetailsInStatus: true),
            DiscordActivity.Lot("Goth", "Pleasantville", building: false));
        Assert.Equal(new DiscordActivity("Playing in Pleasantville"),
            DiscordActivity.Lot(null, "Pleasantville", building: false));
        Assert.Equal(new DiscordActivity("Building in Pleasantville"),
            DiscordActivity.Lot("Goth", "Pleasantville", building: true));
        Assert.Equal(new DiscordActivity("Creating a family", "Pleasantville"),
            DiscordActivity.CreatingFamily("Pleasantville"));
    }

    [Fact]
    public void FollowsTheGameLanguageAndKeepsPlayerNames()
    {
        UiText.Activate(14);
        Assert.Equal(new DiscordActivity("Família Summer", "Winter", DetailsInStatus: true),
            DiscordActivity.Lot("Summer", DiscordActivity.Town(1, "Winter"), building: false));
        Assert.Equal(new DiscordActivity("No mapa: Vizinhança 2"),
            DiscordActivity.Map(DiscordActivity.Town(2, "Neighborhood 2")));
        Assert.Equal(new DiscordActivity("Modo Construção: {1}"), DiscordActivity.Lot(null, "{1}", building: true));
        Assert.Equal(new DiscordActivity("Em jogo: Cidade Velha"),
            DiscordActivity.Lot(null, DiscordActivity.Place(4, "Winter"), building: false));
        Assert.Equal(new DiscordActivity("Criando uma família", "Winter"), DiscordActivity.CreatingFamily("Winter"));
    }

    [Fact]
    public void KeepsLinesWithinTheLengthsDiscordAccepts()
    {
        Assert.Null(DiscordActivity.Lot("Goth", "X", building: false).State);
        Assert.Equal(128, DiscordActivity.Map(new string('a', 300)).Details!.Length);
        string cut = DiscordActivity.Map(new string('a', 119) + "🏠🏠").Details!;
        Assert.Equal(127, cut.Length);
        Assert.False(char.IsSurrogate(cut[^1]));
    }

    [Theory]
    [InlineData("123456789012345678", "123456789012345678")]
    [InlineData(" 1234567890123456789 ", "1234567890123456789")]
    [InlineData("", null)]
    [InlineData("12345", null)]
    [InlineData("12345678901234567x", null)]
    [InlineData(null, null)]
    public void OnlyAcceptsApplicationIds(string? text, string? expected) =>
        Assert.Equal(expected, DiscordPresence.ParseApplicationId(text));

    [Fact]
    public void DefaultsToGameOnlyAndPreservesSavedChoices()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
            var fresh = PlayOptions.Read(root.FullName);
            Assert.True(fresh.DiscordPresence);
            Assert.False(fresh.DiscordGameplayDetails);
            var path = Path.Combine(root.CreateSubdirectory("Settings").FullName, "options.json");
            File.WriteAllText(path, """{"schemaVersion":2,"freeWill":false}""");
            var loaded = PlayOptions.Read(root.FullName);
            Assert.True(loaded.DiscordPresence);
            Assert.False(loaded.DiscordGameplayDetails);

            var details = OriginalOptionsPanelOverlay.PlayOption.DiscordGameplayDetails;
            var master = OriginalOptionsPanelOverlay.PlayOption.DiscordPresence;
            File.WriteAllText(path, JsonSerializer.Serialize(details.Toggled(loaded)));
            var sharing = PlayOptions.Read(root.FullName);
            Assert.True(sharing.DiscordGameplayDetails);
            File.WriteAllText(path, JsonSerializer.Serialize(master.Toggled(sharing)));
            var disabled = PlayOptions.Read(root.FullName);
            Assert.False(disabled.DiscordPresence);
            Assert.False(master.Toggled(disabled).DiscordGameplayDetails);
        }
        finally { root.Delete(true); }
    }

    [Fact]
    public void SendsEachActivityOnceAndClosesWithTheGame()
    {
        var pipe = new FakeDiscord();
        using (var presence = new DiscordPresence("123456789012345678", pipe))
        {
            void CheckGameOnly()
            {
                presence.Show(DiscordActivity.GameOnly);
                var game = pipe.NextActivity();
                foreach (var key in new[] { "details", "state", "timestamps" })
                    Assert.False(game.TryGetProperty(key, out var value) && value.ValueKind != JsonValueKind.Null);
            }

            CheckGameOnly();
            presence.Show(DiscordActivity.Map("Pleasantville"));
            var map = pipe.NextActivity();
            Assert.Equal("Viewing Pleasantville", map.GetProperty("details").GetString());
            Assert.Equal(0, map.TryGetProperty("status_display_type", out var type) ? type.GetInt32() : 0);
            Assert.True(map.GetProperty("timestamps").TryGetProperty("start", out _));

            presence.Show(DiscordActivity.Map("Pleasantville"));
            presence.Show(DiscordActivity.Lot("Goth", "Pleasantville", building: false));
            var lot = pipe.NextActivity();
            Assert.Equal("The Goth family", lot.GetProperty("details").GetString());
            Assert.Equal("Pleasantville", lot.GetProperty("state").GetString());
            Assert.Equal(2, lot.GetProperty("status_display_type").GetInt32());
            CheckGameOnly();
        }
        Assert.True(pipe.Closed.Wait(TimeSpan.FromSeconds(10)));
        Assert.Contains("\"client_id\":\"123456789012345678\"", pipe.Handshake);
    }

    [Fact]
    public void StateNamesTheActiveFamily()
    {
        var root = Directory.CreateTempSubdirectory();
        try
        {
            var names = new FamilyNames();
            using var output = new StringWriter();
            string profile = root.CreateSubdirectory("runtime/profiles/player").FullName;
            var constructor = typeof(SimulationServer).GetConstructors(BindingFlags.NonPublic | BindingFlags.Instance).Single();
            var arguments = constructor.GetParameters().Select(p => p.Name switch
            {
                "output" => output,
                "session" => root.CreateSubdirectory("session").FullName,
                "profile" => profile,
                "game" => root.CreateSubdirectory("game").FullName,
                "house" => (short)5,
                "world" => new SimulationWorld { MenuTextSources = names },
                "activeFamilyChunkId" => (ushort)3,
                "language" => (byte)1,
                _ => (object?)null,
            }).ToArray();
            var server = (SimulationServer)constructor.Invoke(arguments);
            for (int i = 0; i < 2; i++)
            {
                output.GetStringBuilder().Clear();
                Assert.True(server.Handle("""{"id":"s","op":"state"}"""));
                Assert.Contains("\"familyName\":\"Goth\"", output.ToString());
            }
            Assert.Equal(1, names.Reads);
        }
        finally { root.Delete(true); }
    }

    private sealed class FamilyNames : ISimulationMenuTextSources
    {
        public int Reads { get; private set; }
        public string? FamilyName(int familyNumber) { Reads++; return familyNumber == 3 ? "Goth" : null; }
        public int? FamilyAssets(int familyNumber) => null;
        public string? FameTitle(int level) => null;
    }

    /// <summary>Answers the handshake the way the Discord app does and records what the game sends.</summary>
    private sealed class FakeDiscord : INamedPipeClient
    {
        private readonly ConcurrentQueue<PipeFrame> _replies = new();
        private readonly BlockingCollection<JsonElement> _activities = [];
        public ManualResetEventSlim Closed { get; } = new();
        public string Handshake { get; private set; } = "";
        public ILogger Logger { get; set; } = new NullLogger();
        public bool IsConnected { get; private set; }
        public int ConnectedPipe => 0;

        public bool Connect(int pipe) => IsConnected = true;

        public bool ReadFrame(out PipeFrame frame) => _replies.TryDequeue(out frame);

        public bool WriteFrame(PipeFrame frame)
        {
            string text = Encoding.UTF8.GetString(frame.Data);
            if (frame.Opcode == Opcode.Handshake)
            {
                Handshake = text;
                _replies.Enqueue(new PipeFrame
                {
                    Opcode = Opcode.Frame,
                    Data = Encoding.UTF8.GetBytes("""{"cmd":"DISPATCH","evt":"READY","data":{"v":1,"config":{},"user":{"id":"1","username":"player"}}}"""),
                });
            }
            else if (frame.Opcode == Opcode.Frame)
            {
                var args = JsonDocument.Parse(text).RootElement.GetProperty("args");
                if (args.TryGetProperty("activity", out var activity) && activity.ValueKind == JsonValueKind.Object)
                    _activities.Add(activity);
            }
            return true;
        }

        public JsonElement NextActivity()
        {
            Assert.True(_activities.TryTake(out var activity, TimeSpan.FromSeconds(10)), "No activity arrived.");
            return activity;
        }

        public void Close()
        {
            IsConnected = false;
            Closed.Set();
        }

        public void Dispose() => Close();
    }
}
