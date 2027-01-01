using SimsEngine.Simulation;
using Xunit.Abstractions;

namespace SimsEngine.Tests.E2E;

[Collection("Neighborhoods")]
[Trait("Suite", "E2E")]
public sealed class PetReliefTests(ITestOutputHelper output)
{
    [InstalledTheory]
    [InlineData(10)]
    [InlineData(20)]
    public void StrayDogFinishesRelievingItself(int hour)
    {
        var game = E2EHarness.RequireGameDir(63);
        using var profile = E2EHarness.CreateIsolatedProfile(game, 63);
        var family = Path.Combine(profile.TempRoot, "Strays_4000.FAM");
        File.Copy(new[] { Path.Combine(game, "TemplateFamilyUnleashed", "Strays_4000.FAM") }
            .Concat(Directory.EnumerateDirectories(game, "UserData*").Select(dir => Path.Combine(dir, "Patch", "Strays_4000.FAM")))
            .First(File.Exists), family);
        NeighborhoodEdits.ImportFile(family, profile.UserData, game, 1, NeighborhoodEdits.StrayFamilyId);
        using var server = E2EHarness.StartServer(profile, house: 63);
        var world = server.World!;
        world.Clock.Restore(hour, 0, 0);
        var stray = world.Neighbors.Values.First(n => n.PersonData[(int)PersonData.FamilyNumber] == NeighborhoodEdits.StrayFamilyId &&
            (n.PersonData[(int)PersonData.Gender] & 2) != 0);
        var dog = Assert.IsType<XPerson>(world.ObjectFactory!(stray.TypeRecordKey));
        world.Add(dog);
        world.InitializeCreatedPerson(dog);
        world.InitializeCreatedObject(dog);
        world.InitializeCreatedPerson(dog);
        var exit = world.WalkOrder.First(o => o.TypeRecord?.Key == unchecked((int)0x81e6bef9) && o.Position.X > 0).Position;
        world.PlaceCreatedObject(dog, (from x in Enumerable.Range(1, 60)
                                       from y in Enumerable.Range(1, 60)
                                       where !world.IsInteriorRoom(world.RoomAtTile(x, y, 1))
                                       select new ObjectPosition(x * 16 + 8, y * 16 + 8, 1))
            .OrderBy(p => Math.Abs(p.X - exit.X) + Math.Abs(p.Y - exit.Y)).First(p => world.CanPlaceObject(dog, p)));
        foreach (var need in new[] { Motive.Hunger, Motive.Energy, Motive.Fun, Motive.Social, Motive.Hygiene, Motive.Comfort, Motive.Bladder })
            dog[need] = 50;
        Assert.True(world.RestrictStray(dog));

        int Now() => world.Clock.Day * 1440 + world.Clock.Hour * 60 + world.Clock.Minute;
        var start = Now();
        var tries = 0;
        var reliefs = 0;
        var emptied = false;
        world.CaptureExecutionTrace = true;
        while (Now() - start < 1200 && world.ObjectById(dog.Id) == dog)
        {
            server.BatchRun(5);
            foreach (var dialog in world.DialogRecords.Where(d => d.Visible && d.State < 2).ToArray())
                server.HandleJson("dialogResponse", new { token = dialog.Token, code = dialog.Kind == 5 ? 1 : 0, text = "" });
            server.DrainEvents();
            tries += world.ExecutionTrace.Count(t => t.ObjectId == dog.Id && t.Tree == 8237 && t.Instruction == 0);
            world.ClearExecutionTraces();
            var full = dog[Motive.Bladder] > 90;
            if (full && !emptied) reliefs++;
            emptied = full || emptied && dog[Motive.Bladder] > 80;
        }
        output.WriteLine($"{tries} tries, {reliefs} reliefs in {Now() - start} minutes");
        Assert.NotEqual(0, reliefs);
        Assert.True(tries <= reliefs + 2, $"Tried to relieve itself {tries} times for {reliefs} reliefs.");
    }
}
