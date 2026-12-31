using System.Text.Json;
using SimsEngine.Content;
using SimsEngine.Formats;
using SimsEngine.Simulation;
using SimsSDL.Client;
using SimsSDL.Core;
using SimsSimulation;

namespace SimsEngine.Tests.E2E;

[Collection("Neighborhoods")]
[Trait("Suite", "E2E")]
public sealed class StarAwardTests
{
    private static ObjectEntry[] Awards(SimulationWorld world) => world.ObjectRegistry!.Entries
        .Where(entry => entry.Source.EndsWith("StarAwards.iff", StringComparison.OrdinalIgnoreCase)).ToArray();

    [Theory]
    [InlineData(0)]
    [InlineData(1)]
    [InlineData(3)]
    [InlineData(5)]
    [InlineData(7)]
    public void SimsCarryTheirAwardsHomeWhicheverWayTheyFace(short direction)
    {
        using var profile = E2EHarness.CreateIsolatedProfile(E2EHarness.RequireGameDir(5), 5);
        using var server = E2EHarness.StartServer(profile, house: 5);
        var world = server.World!;
        var sim = (XPerson)world.ObjectById((short)server.State().GetProperty("selectedSim").GetInt32())!;
        var plugin = world.WalkOrder.First(item => (item.TypeRecord?.BehaviorScope as BehaviorScope)?.Private.Source
            .Contains("NeighborhoodPhonePlugin", StringComparison.OrdinalIgnoreCase) == true);
        var award = Awards(world).First(entry => entry.Definition[ObjdField.BaseGraphic] == 300);
        var inventory = world.NeighborInventory(sim[PersonData.NeighborId]);
        inventory.Add(7, 0x11223344, 1);
        inventory.Add(4, unchecked((int)award.Guid), 1);
        var spawn = world.ObjectRegistry!.Find((uint)plugin.TypeRecord!.Key)!
            .FindInteractionTable((BehaviorScope)plugin.TypeRecord.BehaviorScope!, 1, null)!
            .Interactions.First(entry => entry.ActionTree == 4104);
        var response = server.HandleJson("interact", new { objectID = plugin.Id, interaction = spawn.TtaIndex });
        Assert.True(response.GetProperty("ok").GetBoolean(), response.ToString());

        XObject? held = null;
        for (var tick = 0; tick < 200 && held is null; tick++)
        {
            sim[ObjectData.Direction] = direction;
            server.Step(1);
            held = world.ObjectTableEntry(sim.Slots[1]);
        }
        Assert.NotNull(held);
        Assert.Equal(award.Guid, (uint)held.TypeRecord!.Key);
        Assert.Equal(direction & 6, held[ObjectData.Direction]);
        for (var tick = 0; tick < 40; tick++)
        {
            server.Step(1);
            Assert.Equal(held.StackObjectKey, sim.Slots[1]);
            var (scene, _) = LotScene.Load(server.LatestScenePath());
            Assert.True(scene.Sprites.Any(sprite => sprite.ObjectID == held.Id), $"tick {tick}, facing {held[ObjectData.Direction]}");
        }
    }

    [Fact]
    public void LongItemDescriptionsWrapWithoutLosingWords()
    {
        var font = new SimsBitmapFont(new GameContent(E2EHarness.RequireGameDir()).Read("UIGraphics/Fonts/variablesans_07.ffn"));
        var description = string.Join(' ', Enumerable.Repeat("While the actual origin of the black rose remains mysterious.", 8));
        var tip = PlacementTooltip.RasterizeHiDpi("Black Roses\n" + description, font);
        Assert.InRange(tip.LogicalWidth, 200, PlacementTooltip.MaximumTextWidth + 10);
        Assert.True(tip.LogicalHeight > font.LineHeight * 5);
        Assert.Equal(description, string.Join(' ', font.WrappedLines(description, PlacementTooltip.MaximumTextWidth)));
    }

    [Fact]
    public void AwardDialogShowsTheWholeAward()
    {
        using var profile = E2EHarness.CreateIsolatedProfile(E2EHarness.RequireGameDir(5), 5);
        using var server = E2EHarness.StartServer(profile, house: 5);
        var world = server.World!;
        var images = new PanelImages(profile.TempRoot, world.ObjectRegistry!);
        foreach (var award in Awards(world))
        {
            var item = world.ObjectFactory!(unchecked((int)award.Guid))!;
            var image = images.DialogImage(new SimulationDialogRecord("award", item, item, 1, "", "", null, null, null));
            Assert.NotNull(image);
            var file = JsonSerializer.SerializeToElement(image).GetProperty("file").GetString()!;
            var shown = File.ReadAllBytes(Path.Combine(profile.TempRoot, file));
            var (width, height, _) = BitmapCodec.Read(shown);
            Assert.Equal((133, 103), (width, height));
        }
    }
}
