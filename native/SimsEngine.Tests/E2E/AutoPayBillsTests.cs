using SimsEngine.Content;
using SimsEngine.Simulation;

namespace SimsEngine.Tests.E2E;

[Collection("Neighborhoods")]
[Trait("Suite", "E2E")]
public sealed class AutoPayBillsTests
{
    private const uint BillGuid = 0xd840f488;
    private const uint MailboxGuid = 0xef121974;
    private const uint GenieLampGuid = 0xe1b42acd;

    [InstalledFact]
    public void GenieSpawnedBillsArePaidOnceAfterGrace()
    {
        using var home = new Home();
        var sim = home.World.WalkOrder.OfType<XPerson>().First(person => person[PersonData.FamilyNumber] > 0);
        var lamp = Assert.IsType<XObject>(home.World.ObjectFactory!.Invoke(unchecked((int)GenieLampGuid)));
        home.World.Add(lamp);
        home.World.InitializeCreatedObject(lamp);
        home.World.PlaceObject(lamp, sim.Position);
        var scope = Assert.IsType<BehaviorScope>(lamp.TypeRecord!.BehaviorScope);
        var tree = scope.FindNamedTree("bad money");
        Assert.NotEqual(0, tree);
        Assert.True(TreeRunner.RunWithParameters(home.World, sim, scope, tree, lamp.StackObjectKey, []));
        var bills = home.World.WalkOrder.Where(item => unchecked((uint)(item.TypeRecord?.Key ?? 0)) == BillGuid).ToArray();
        Assert.Equal(3, bills.Length);
        Assert.All(bills, bill => Assert.True(bill.Position.X >= 0 && bill.Position.Y >= 0));
        Assert.All(bills, bill => Assert.Equal(0, bill.Attributes[7]));
        var total = bills.Sum(bill => bill.Attributes[0]);
        Assert.True(total > 0);
        home.Budget.AlterFamilyBudget(0, -100000);
        var funds = home.Budget.ReadFamilyBudget();
        home.SetEnabled(true);
        home.Advance(870);
        Assert.Equal(funds, home.Budget.ReadFamilyBudget());
        home.Advance(600);
        Assert.All(bills, bill => Assert.Null(home.World.ObjectById(bill.Id)));
        Assert.Equal(funds - total, home.Budget.ReadFamilyBudget());
        home.Advance(1000);
        Assert.Equal(funds - total, home.Budget.ReadFamilyBudget());
    }

    [InstalledFact]
    public void MailCarrierDeliversBeforeAutomaticPayment()
    {
        using var home = new Home();
        home.SetEnabled(true);
        var scope = Assert.IsType<BehaviorScope>(home.Mailbox.TypeRecord!.BehaviorScope);
        var force = scope.FindNamedTree("Force Bill Delivery");
        Assert.NotEqual(0, force);
        Assert.True(TreeRunner.RunWithParameters(home.World, home.Mailbox, scope, force, home.Mailbox.StackObjectKey, []));
        var bill = Assert.Single(home.World.WalkOrder, item => unchecked((uint)(item.TypeRecord?.Key ?? 0)) == BillGuid);
        bill.Attributes[0] = 137;
        var funds = home.Budget.ReadFamilyBudget();
        for (var batch = 0; batch < 120 && bill.Attributes[7] != 1; batch++)
        {
            home.Advance(100);
            Assert.Same(bill, home.World.ObjectById(bill.Id));
            Assert.Equal(funds, home.Budget.ReadFamilyBudget());
        }
        Assert.Equal(1, bill.Attributes[7]);
        home.Advance(1200);
        Assert.Null(home.World.ObjectById(bill.Id));
        Assert.Equal(funds - 137, home.Budget.ReadFamilyBudget());
        Assert.Equal(0, home.Mailbox.Attributes[1]);
    }

    [InstalledFact]
    public void DeliveredBillIsPaidOnceAfterGraceAndStaysPaidAfterReload()
    {
        using var home = new Home();
        var bill = home.CreateBill(137);
        var sim = home.World.WalkOrder.OfType<XPerson>().First(person => person[PersonData.FamilyNumber] > 0);
        home.World.PlaceObject(bill, sim.Position);
        Assert.True(bill.Position.X >= 0 && bill.Position.Y >= 0);
        var initialFunds = home.Budget.ReadFamilyBudget();
        home.SetEnabled(true);
        home.Advance(1000);
        Assert.Equal(initialFunds, home.Budget.ReadFamilyBudget());
        Assert.Same(bill, home.World.ObjectById(bill.Id));

        home.Deliver(bill);
        var billExpenses = home.Server.State().GetProperty("budgetReport").GetProperty("today")[4].GetInt32();
        home.Advance(870);
        Assert.Equal(initialFunds, home.Budget.ReadFamilyBudget());
        home.Advance(100);
        Assert.Null(home.World.ObjectById(bill.Id));
        Assert.Equal(initialFunds - 137, home.Budget.ReadFamilyBudget());
        Assert.Equal(billExpenses + 137, home.Server.State().GetProperty("budgetReport").GetProperty("today")[4].GetInt32());
        Assert.Equal(0, home.Mailbox.Attributes[1]);
        Assert.True(home.Mailbox.Relationships.Count(bill.Id) == 0 || home.Mailbox.Relationships.Get(bill.Id, 0) == 0);
        home.Advance(1000);
        Assert.Equal(initialFunds - 137, home.Budget.ReadFamilyBudget());
        Assert.True(home.Server.HandleJson("save", new { slot = "autopay", lot = true }).GetProperty("ok").GetBoolean());
        Assert.True(home.Server.HandleJson("load", new { slot = "autopay" }).GetProperty("ok").GetBoolean());
        Assert.Equal(initialFunds - 137, home.Server.World!.FamilyBudget!.ReadFamilyBudget());
        Assert.DoesNotContain(home.Server.World.WalkOrder, item => unchecked((uint)(item.TypeRecord?.Key ?? 0)) == BillGuid);
    }

    [InstalledFact]
    public void CollectedBillOnTheLotIsPaidInTheBackground()
    {
        using var home = new Home();
        var bill = home.CreateBill(137);
        home.Deliver(bill);
        home.Mailbox.Relationships.Set(bill.Id, 0, 0);
        home.Mailbox.Attributes[1]--;
        bill.Attributes[7] = 2;
        var sim = home.World.WalkOrder.OfType<XPerson>().First(person => person[PersonData.FamilyNumber] > 0);
        home.World.PlaceObject(bill, sim.Position);
        Assert.True(bill.Position.X >= 0 && bill.Position.Y >= 0);
        var funds = home.Budget.ReadFamilyBudget();
        home.SetEnabled(true);
        home.Advance(1200);
        Assert.Null(home.World.ObjectById(bill.Id));
        Assert.Equal(funds - 137, home.Budget.ReadFamilyBudget());
        Assert.Equal(0, home.Mailbox.Attributes[1]);
    }

    [InstalledFact]
    public void WaitsForMailboxUseAndCanPayTheNextDelivery()
    {
        using var home = new Home();
        var bill = home.CreateBill(137);
        home.Deliver(bill);
        var funds = home.Budget.ReadFamilyBudget();
        home.Mailbox[ObjectData.UseCount] = 1;
        home.SetEnabled(true);
        home.Advance(1200);
        Assert.Same(bill, home.World.ObjectById(bill.Id));
        Assert.Equal(funds, home.Budget.ReadFamilyBudget());

        home.Mailbox[ObjectData.UseCount] = 0;
        home.Advance(1200);
        Assert.Null(home.World.ObjectById(bill.Id));
        var next = home.CreateBill(55);
        home.Deliver(next);
        home.Advance(1200);
        Assert.Null(home.World.ObjectById(next.Id));
        Assert.Equal(funds - 192, home.Budget.ReadFamilyBudget());
        Assert.Equal(0, home.Mailbox.Attributes[1]);
    }

    [InstalledFact]
    public void OldestBillIsPaidFirstWhenOnlyOneIsAffordable()
    {
        using var home = new Home();
        var oldBill = home.CreateBill(200);
        home.Deliver(oldBill);
        var newBill = home.CreateBill(100);
        home.Deliver(newBill);
        Assert.True(oldBill.Attributes[4] < newBill.Attributes[4]);
        home.Budget.AlterFamilyBudget(0, home.Budget.ReadFamilyBudget() - 200);
        home.SetEnabled(true);
        home.Advance(1200);
        Assert.Null(home.World.ObjectById(oldBill.Id));
        Assert.Same(newBill, home.World.ObjectById(newBill.Id));
        Assert.Equal(0, home.Budget.ReadFamilyBudget());
        Assert.Equal(1, home.Mailbox.Attributes[1]);
        Assert.Equal(1, home.Mailbox.Relationships.Get(newBill.Id, 0));
    }

    [InstalledFact]
    public void DisabledAndBuildModeDoNotPayAndUnaffordableBillsRemain()
    {
        using var home = new Home();
        var bill = home.CreateBill(137);
        home.Deliver(bill);
        var funds = home.Budget.ReadFamilyBudget();
        home.Advance(1000);
        Assert.Same(bill, home.World.ObjectById(bill.Id));
        Assert.Equal(funds, home.Budget.ReadFamilyBudget());

        home.SetEnabled(true);
        Assert.True(home.Server.HandleJson("mode", new { mode = "build" }).GetProperty("ok").GetBoolean());
        home.Advance(1000);
        Assert.Equal(funds, home.Budget.ReadFamilyBudget());
        Assert.Same(bill, home.World.ObjectById(bill.Id));

        Assert.True(home.Server.HandleJson("mode", new { mode = "live" }).GetProperty("ok").GetBoolean());
        home.Budget.AlterFamilyBudget(0, funds);
        home.Advance(1200);
        Assert.Equal(0, home.Budget.ReadFamilyBudget());
        Assert.Same(bill, home.World.ObjectById(bill.Id));
        Assert.Equal(1, home.Mailbox.Attributes[1]);
        Assert.Equal(1, home.Mailbox.Relationships.Get(bill.Id, 0));
        Assert.Single(home.Server.AllEvents, item =>
            item.TryGetProperty("type", out var type) && type.GetString() == "visitNotice" &&
            item.TryGetProperty("title", out var title) && title.GetString() == "Auto Pay Bills");
    }

    private sealed class Home : IDisposable
    {
        private readonly IsolatedProfileScope profile;
        public ServerSession Server { get; }
        public SimulationWorld World => Server.World!;
        public IFamilyBudget Budget => World.FamilyBudget!;
        public XObject Mailbox { get; }

        public Home()
        {
            var game = E2EHarness.RequireGameDir(5);
            profile = E2EHarness.CreateIsolatedProfile(game, 5);
            Server = E2EHarness.StartServer(profile, house: 5);
            Server.HandleJson("freeWill", new { enabled = false });
            Server.HandleJson("cheat", new { code = "rosebud" });
            Mailbox = World.WalkOrder.First(item => unchecked((uint)(item.TypeRecord?.Key ?? 0)) == MailboxGuid);
        }

        public XObject CreateBill(short amount)
        {
            var before = World.WalkOrder.ToHashSet();
            var scope = Assert.IsType<BehaviorScope>(Mailbox.TypeRecord!.BehaviorScope);
            var tree = scope.FindNamedTree("create bill");
            Assert.NotEqual(0, tree);
            Assert.True(TreeRunner.RunWithParameters(World, Mailbox, scope, tree, Mailbox.StackObjectKey, []));
            var bill = Assert.Single(World.WalkOrder, item => !before.Contains(item) && unchecked((uint)(item.TypeRecord?.Key ?? 0)) == BillGuid);
            bill.Attributes[0] = amount;
            return bill;
        }

        public void Deliver(XObject bill)
        {
            Assert.Equal(1, Mailbox.Relationships.Get(bill.Id, 0));
            bill.Attributes[7] = 1;
            Mailbox.Attributes[3] = 1;
        }

        public void SetEnabled(bool enabled) =>
            Assert.True(Server.HandleJson("autoPayBills", new { enabled }).GetProperty("ok").GetBoolean());

        public void Advance(int ticks)
        {
            while (ticks > 0)
            {
                foreach (var dialog in World.DialogRecords.Where(item => item.Visible && item.State < 2).ToArray())
                    Server.HandleJson("dialogResponse", new { token = dialog.Token, code = 0 });
                var batch = Math.Min(30, ticks);
                Server.BatchRun(batch);
                ticks -= batch;
            }
            Assert.Empty(World.ThreadErrors);
            Assert.Equal(System.Text.Json.JsonValueKind.Null, Server.State().GetProperty("simulationError").ValueKind);
        }

        public void Dispose()
        {
            Server.Dispose();
            profile.Dispose();
        }
    }
}
