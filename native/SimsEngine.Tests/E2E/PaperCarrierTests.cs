using SimsEngine.Simulation;
using SimsSimulation;

namespace SimsEngine.Tests.E2E;

[Collection("Neighborhoods")]
[Trait("Suite", "E2E")]
public sealed class PaperCarrierTests
{
    private const int Carrier = unchecked((int)0xdd0a4385);

    [InstalledFact]
    public void PaperGirlLeavesWhenABlockedDropKeepsHerAtTopPriority()
    {
        const short house = 7;
        var game = E2EHarness.RequireGameDir(house);
        using var profile = E2EHarness.CreateIsolatedProfile(game, house);
        using var server = E2EHarness.StartServer(profile, house: house);
        server.HandleJson("freeWill", new { enabled = true });
        server.World!.Clock.Restore(4, 55, 0);

        XPerson? Girl() => server.World!.WalkOrder.OfType<XPerson>().FirstOrDefault(p => p.TypeRecord?.Key == Carrier);
        bool Runs(XPerson girl, int tree) => server.World!.SavedExecutionStacks[girl.Id].Frames.Any(f => f.TreeId == tree);
        void AdvanceUntil(Func<bool> done, int ticks, string expected, int step = 10)
        {
            for (var i = 0; i < ticks / step && !done(); i++)
            {
                server.BatchRun(step);
                foreach (var dialog in server.World!.DialogRecords.Where(d => d.Visible && d.State < 2).ToArray())
                    server.HandleJson("dialogResponse", new { token = dialog.Token, code = 0 });
            }
            Assert.True(done(), expected);
        }

        AdvanceUntil(() => Girl() is { } girl && Runs(girl, 4099), 12000, "The paper girl never reached the mailbox.");
        AdvanceUntil(() => Girl() is { } girl && Runs(girl, 368), 2000, "The paper girl never started to leave.", step: 1);
        Assert.Null(Girl()!.CurrentActionRecord?.Owner);
        Girl()![PersonData.Priority] = 100;
        AdvanceUntil(() => Girl() is null, 3000, "The paper girl is still standing on the lot.");
    }
}
