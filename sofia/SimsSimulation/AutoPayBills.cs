using SimsEngine.Simulation;

namespace SimsSimulation;

internal sealed partial class SimulationServer
{
    private const uint BillGuid = 0xd840f488;
    private const int BillGraceMinutes = 30;
    private const int BillAmount = 0;
    private const int BillIndex = 4;
    private const int BillOverdueStage = 5;
    private const int BillDeliveryState = 7;
    private const int MailboxBillCount = 1;
    private readonly Dictionary<XObject, long> autoPaySeen = [];
    private readonly HashSet<XObject> autoPayWarned = [];
    private SimulationWorld? autoPayWorld;
    private long autoPayLastMinute = -1;

    private void ResetAutoPayBills()
    {
        autoPaySeen.Clear();
        autoPayWarned.Clear();
        autoPayWorld = null;
        autoPayLastMinute = -1;
    }

    private void AutoPayBillsTick(SimulationWorld current)
    {
        var minute = (long)current.Clock.Day * 1440 + current.Clock.Hour * 60 + current.Clock.Minute;
        if (!ReferenceEquals(current, autoPayWorld) || minute < autoPayLastMinute)
        {
            ResetAutoPayBills();
            autoPayWorld = current;
        }
        autoPayLastMinute = minute;
        var mailbox = current.WalkOrder.FirstOrDefault(item => unchecked((uint)(item.TypeRecord?.Key ?? 0)) == MailboxGuid);
        if (mailbox is null || mailbox.Attributes.Length < 4 || current.FamilyBudget is not { } budget)
            return;

        var bills = current.WalkOrder
            .Where(item => unchecked((uint)(item.TypeRecord?.Key ?? 0)) == BillGuid && item.Attributes.Length >= 8)
            .ToArray();
        foreach (var old in autoPaySeen.Keys.Where(item => !bills.Contains(item)).ToArray())
            autoPaySeen.Remove(old);
        autoPayWarned.RemoveWhere(item => !bills.Contains(item));

        foreach (var bill in bills.OrderByDescending(item => item.Attributes[BillOverdueStage]).ThenBy(item => item.Attributes[BillIndex]))
        {
            // Genie bills are placed directly on the lot in state 0; undelivered mailbox bills also use state 0.
            var linkedToMailbox = mailbox.Relationships.Count(bill.Id) > 0 && mailbox.Relationships.Get(bill.Id, 0) == 1;
            var inMailbox = bill.Attributes[BillDeliveryState] == 1;
            var onLot = (bill.Attributes[BillDeliveryState] == 2 ||
                         (bill.Attributes[BillDeliveryState] == 0 && !linkedToMailbox)) &&
                        bill.Position.X >= 0 && bill.Position.Y >= 0;
            if ((!inMailbox && !onLot) || bill.Attributes[BillAmount] <= 0 ||
                current.PendingRemovals.Contains(bill.Id) || bill[ObjectData.UseCount] != 0 ||
                bill.MultiTileMasterId != 0 || bill.MultiTileNextId != 0 ||
                (inMailbox && (mailbox[ObjectData.UseCount] != 0 || mailbox.Attributes[MailboxBillCount] <= 0 ||
                    !linkedToMailbox)) ||
                (bill[ObjectData.ContainerId] != 0 && current.ClockManager.ObjectAt(bill[ObjectData.ContainerId]) is XPerson) ||
                BillInteractionPending(current, bill, inMailbox ? mailbox : null))
            {
                autoPaySeen.Remove(bill);
                continue;
            }

            if (!autoPaySeen.TryGetValue(bill, out var seen))
            {
                autoPaySeen[bill] = minute;
                continue;
            }
            if (minute - seen < BillGraceMinutes) continue;

            var amount = bill.Attributes[BillAmount];
            if (amount > budget.ReadFamilyBudget())
            {
                if (autoPayWarned.Add(bill))
                    ShowVisitNotice("Auto Pay Bills", $"Your household cannot afford the §{amount} bill. It remains unpaid.");
                continue;
            }

            var frame = new StackFrame(0, [], []);
            var result = RemoveObjectInstancePrimitive.Execute(new TreeContext(current, bill, frame), [0, 0, 1, 0, 0, 0, 0, 0]);
            if (result != PrimitiveResult.True)
                throw new InvalidOperationException($"Could not remove paid bill {bill.Id}.");

            if (inMailbox)
            {
                // Match Get Mail's relationship and outstanding-mail count updates.
                mailbox.Relationships.Set(bill.Id, 0, 0);
                mailbox.Attributes[MailboxBillCount]--;
            }
            if (!current.KillObject(bill.Id))
                throw new InvalidOperationException($"Could not finalize removal of paid bill {bill.Id}.");
            current.PendingRemovals.Remove(bill.Id);
            budget.AlterFamilyBudget(4, amount);
            saveDirty = true;
            autoPaySeen.Remove(bill);
            autoPayWarned.Remove(bill);
            ShowVisitNotice("Auto Pay Bills", $"Paid §{amount} in household bills.");
        }
    }

    private static bool BillInteractionPending(SimulationWorld current, XObject bill, XObject? mailbox)
    {
        static bool Targets(ActionQueueSlot? action, XObject target) =>
            ReferenceEquals(action?.Owner, target) || ReferenceEquals(action?.Secondary, target);

        foreach (var person in current.WalkOrder.OfType<XPerson>())
        {
            if (Targets(person.CurrentActionRecord, bill) ||
                (mailbox is not null && Targets(person.CurrentActionRecord, mailbox)))
                return true;
            for (var index = person.ActionQueueCurrent; index < person.ActionQueueEnd; index++)
            {
                var action = person.ActionQueue[index & 7];
                if (Targets(action, bill) || (mailbox is not null && Targets(action, mailbox)))
                    return true;
            }
        }
        return false;
    }
}
