codeunit 50152 "ALP Step Report Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit Assert;
        Helper: Codeunit "ALP Test Helper";
        LibraryManufacturing: Codeunit "Library - Manufacturing";

    [Test]
    procedure Final_ObserverMode_RecordsOnRoutingLineWithoutPosting()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
        CapacityLedgerEntry: Record "Capacity Ledger Entry";
        StatusBefore: Enum "Prod. Order Routing Status";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        StatusBefore := RoutingLine."Routing Status";
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 9, true);
        StepReport."Scrap Quantity" := 1;

        Helper.Report(StepReport);

        Assert.AreEqual(StepReport.Result::Recorded, StepReport.Result, 'Result');
        Assert.AreEqual(StepReport.Status::Active, StepReport.Status, 'Status');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.IsTrue(RoutingLine."ALP Exec. Finished", 'Step must be marked finished');
        Assert.AreEqual(9, RoutingLine."ALP Output Qty.", 'Output');
        Assert.AreEqual(1, RoutingLine."ALP Scrap Qty.", 'Scrap');
        Assert.AreEqual(StepReport."Period End", RoutingLine."ALP Exec. Finished At", 'Finished at the end of the final period');
        Assert.AreEqual(StatusBefore, RoutingLine."Routing Status", 'Observer mode must not change routing status');
        CapacityLedgerEntry.SetRange("Order No.", ProductionOrder."No.");
        Assert.RecordIsEmpty(CapacityLedgerEntry);
    end;

    [Test]
    procedure Final_PostMode_PostsOutputAndFinishesOperation()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
        CapacityLedgerEntry: Record "Capacity Ledger Entry";
    begin
        Helper.SetPostOutput(true);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);

        Helper.Report(StepReport);

        Assert.AreEqual(StepReport.Result::Posted, StepReport.Result, 'Result');
        Assert.AreEqual(10, StepReport."Posted Output Quantity", 'Booked output of the period');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(RoutingLine."Routing Status"::Finished, RoutingLine."Routing Status", 'Posting with Finished must finish the operation');
        CapacityLedgerEntry.Get(StepReport."Capacity Ledger Entry No.");
        Assert.AreEqual(10, CapacityLedgerEntry."Output Quantity", 'Posted output');
        Assert.AreEqual(StepReport."Production Date", CapacityLedgerEntry."Posting Date", 'Posted on the production date');
        Helper.SetPostOutput(false);
    end;

    [Test]
    procedure Final_PostMode_LastOperationBooksOutputToInventory()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        ItemLedgerEntry: Record "Item Ledger Entry";
    begin
        Helper.SetPostOutput(true);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.FinishStep(ProductionOrder, '10', 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '20'), 'p1', 8, true);

        Helper.Report(StepReport);

        ItemLedgerEntry.Get(StepReport."Item Ledger Entry No.");
        Assert.AreEqual(ItemLedgerEntry."Entry Type"::Output, ItemLedgerEntry."Entry Type", 'Entry type');
        Assert.AreEqual(8, ItemLedgerEntry.Quantity, 'Output on the last operation goes to inventory');
        Helper.SetPostOutput(false);
    end;

    [Test]
    procedure Interim_PostMode_PostsWithoutFinishingThenFinalPostsTheRest()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        Interim: Record "ALP Step Report";
        Final: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
        CapacityLedgerEntry: Record "Capacity Ledger Entry";
    begin
        Helper.SetPostOutput(true);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(Interim, Helper.StepId(ProductionOrder, '10'), 'shift-1', 6, false);

        Helper.Report(Interim);

        Assert.AreEqual(Interim.Result::Posted, Interim.Result, 'Interim result');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreNotEqual(RoutingLine."Routing Status"::Finished, RoutingLine."Routing Status", 'An interim report must not finish the operation');
        Assert.IsFalse(RoutingLine."ALP Exec. Finished", 'Not finished yet');

        Helper.NewReport(Final, Helper.StepId(ProductionOrder, '10'), 'shift-2', 4, true);
        Final."Period Start" := Helper.Utc(WorkDate(), '09:00:00');
        Final."Period End" := Helper.Utc(WorkDate(), '10:00:00');
        Helper.Report(Final);

        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(RoutingLine."Routing Status"::Finished, RoutingLine."Routing Status", 'The final report finishes the operation');
        Assert.AreEqual(10, RoutingLine."ALP Output Qty.", 'Output is the sum of the periods');
        CapacityLedgerEntry.SetRange("Order No.", ProductionOrder."No.");
        CapacityLedgerEntry.SetRange("Operation No.", '10');
        CapacityLedgerEntry.CalcSums("Output Quantity");
        Assert.AreEqual(10, CapacityLedgerEntry."Output Quantity", 'Posted output over both periods');
        Helper.SetPostOutput(false);
    end;

    [Test]
    procedure Revision_PostMode_PostsTheDifferenceOnTheOriginalDate()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        Original: Record "ALP Step Report";
        Revision: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
        CapacityLedgerEntry: Record "Capacity Ledger Entry";
    begin
        Helper.SetPostOutput(true);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(Original, Helper.StepId(ProductionOrder, '10'), 'day-1', 6, false);
        Original."Period Start" := Helper.Utc(CalcDate('<-1D>', WorkDate()), '08:00:00');
        Original."Period End" := Helper.Utc(CalcDate('<-1D>', WorkDate()), '16:00:00');
        Helper.Report(Original);

        // The operator corrects the period the next day: 5 good parts, 40 run minutes.
        Helper.Revise(Revision, Original);
        Revision."Output Quantity" := 5;
        Revision."Run Minutes" := 40;
        Helper.Report(Revision);

        Assert.AreEqual(Revision.Result::Posted, Revision.Result, 'Result');
        Original.Get(Original."Entry No.");
        Assert.AreEqual(Original.Status::Superseded, Original.Status, 'The earlier revision is superseded');
        CapacityLedgerEntry.Get(Revision."Capacity Ledger Entry No.");
        Assert.AreEqual(-1, CapacityLedgerEntry."Output Quantity", 'Only the difference is posted');
        Assert.AreEqual(CalcDate('<-1D>', WorkDate()), CapacityLedgerEntry."Posting Date", 'On the corrected period''s date');
        CapacityLedgerEntry.Reset();
        CapacityLedgerEntry.SetRange("Order No.", ProductionOrder."No.");
        CapacityLedgerEntry.SetRange("Operation No.", '10');
        CapacityLedgerEntry.CalcSums("Output Quantity");
        Assert.AreEqual(5, CapacityLedgerEntry."Output Quantity", 'Booked output matches the corrected period');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(5, RoutingLine."ALP Output Qty.", 'Superseded reports do not count');
        Helper.SetPostOutput(false);
    end;

    [Test]
    procedure Revision_PostMode_LastOperationLowerOutput_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        Original: Record "ALP Step Report";
        Revision: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(true);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(Original, Helper.StepId(ProductionOrder, '20'), 'day-1', 6, false);
        Helper.Report(Original);
        Helper.Revise(Revision, Original);
        Revision."Output Quantity" := 5;

        asserterror Helper.Report(Revision);

        Assert.ExpectedError('cannot be lowered');
        Helper.SetPostOutput(false);
    end;

    [Test]
    procedure Revision_ObserverMode_LastOperationLowerOutput_IsRecorded()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        Original: Record "ALP Step Report";
        Revision: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(Original, Helper.StepId(ProductionOrder, '20'), 'day-1', 6, true);
        Helper.Report(Original);
        Helper.Revise(Revision, Original);
        Revision."Output Quantity" := 5;

        Helper.Report(Revision);

        Assert.AreEqual(Revision.Result::Recorded, Revision.Result, 'Nothing is posted, so nothing is in the way');
        Helper.GetRoutingLine(ProductionOrder, '20', RoutingLine);
        Assert.AreEqual(5, RoutingLine."ALP Output Qty.", 'Output follows the correction');
    end;

    [Test]
    procedure Revision_TakingBackFinal_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        Original: Record "ALP Step Report";
        Revision: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(Original, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);
        Helper.Report(Original);
        Helper.Revise(Revision, Original);
        Revision.Final := false;

        asserterror Helper.Report(Revision);

        Assert.ExpectedError('cannot take that back');
    end;

    [Test]
    procedure SameEventTwice_IsDuplicate()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        Again: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);
        Helper.Report(StepReport);

        Again := StepReport;
        Again."Entry No." := 0;
        Again."Output Quantity" := 3;
        Helper.Report(Again);

        Assert.AreEqual(Again.Result::Duplicate, Again.Result, 'A repeated event must be a duplicate');
    end;

    [Test]
    procedure NewPeriodOnDoneStep_IsDuplicate()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.FinishStep(ProductionOrder, '10', 10);

        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'another', 4, true);
        Helper.Report(StepReport);

        Assert.AreEqual(StepReport.Result::Duplicate, StepReport.Result, 'The first finish wins');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(10, RoutingLine."ALP Output Qty.", 'Output of the first finish stays');
    end;

    [Test]
    procedure EarlierPeriodOfStepFinishedByReport_PostsOnItsOwnDate()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
        CapacityLedgerEntry: Record "Capacity Ledger Entry";
    begin
        Helper.SetPostOutput(true);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.FinishStep(ProductionOrder, '10', 10);

        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'forgotten', 0, false);
        StepReport."Setup Minutes" := 0;
        StepReport."Period Start" := Helper.Utc(CalcDate('<-1D>', WorkDate()), '08:00:00');
        StepReport."Period End" := Helper.Utc(CalcDate('<-1D>', WorkDate()), '09:00:00');
        Helper.Report(StepReport);

        Assert.AreEqual(StepReport.Result::Posted, StepReport.Result, 'Result');
        CapacityLedgerEntry.Get(StepReport."Capacity Ledger Entry No.");
        Assert.AreEqual(CalcDate('<-1D>', WorkDate()), CapacityLedgerEntry."Posting Date", 'Posted on its own date');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(10, RoutingLine."ALP Output Qty.", 'Output unchanged');
        Assert.AreEqual(RoutingLine."Routing Status"::Finished, RoutingLine."Routing Status", 'The step stays finished');
        Helper.SetPostOutput(false);
    end;

    [Test]
    procedure Revision_AfterClockChange_KeepsProductionDate()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        Revision: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(false);
        Helper.SetClock('W. Europe Standard Time', 060000T);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'night', 10, true);
        StepReport."Period Start" := Helper.Utc(CalcDate('<-1D>', WorkDate()), '21:00:00');
        StepReport."Period End" := Helper.Utc(WorkDate(), '03:30:00');
        Helper.Report(StepReport);

        Helper.SetClock('W. Europe Standard Time', 0T);
        Helper.Revise(Revision, StepReport);
        Revision."Run Minutes" := 40;
        Helper.Report(Revision);

        Assert.AreEqual(CalcDate('<-1D>', WorkDate()), Revision."Production Date", 'The original date');
        Helper.SetClock('', 0T);
    end;

    [Test]
    procedure BeforePreviousStep_IsRecorded()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
    begin
        // A shift lead started the later step first: the shop floor's fact is kept, not refused.
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '20'), 'p1', 10, true);

        Helper.Report(StepReport);

        Assert.AreEqual(StepReport.Result::Recorded, StepReport.Result, 'Result');
        Helper.GetRoutingLine(ProductionOrder, '20', RoutingLine);
        Assert.IsTrue(RoutingLine."ALP Exec. Finished", 'The later step is finished');
        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.IsFalse(RoutingLine."ALP Exec. Finished", 'The earlier step stays open');
    end;

    [Test]
    procedure HeldOrder_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        ProductionOrder.Get(ProductionOrder.Status, ProductionOrder."No."); // The refresh changed it.
        ProductionOrder."ALP Held" := true;
        ProductionOrder.Modify();
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);

        asserterror Helper.Report(StepReport);

        Assert.ExpectedError('is on hold');
    end;

    [Test]
    procedure NegativeQuantity_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', -1, true);

        asserterror Helper.Report(StepReport);

        Assert.ExpectedError('must not be negative');
    end;

    [Test]
    procedure MissingPeriod_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);
        StepReport."Period Start" := 0DT;

        asserterror Helper.Report(StepReport);

        Assert.ExpectedError('are required');
    end;

    [Test]
    procedure RanOnMachineCenterOfPlannedWorkCenter_StaysOnWorkCenter()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        MachineCenter: Record "Machine Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        LibraryManufacturing.CreateMachineCenterWithCalendar(MachineCenter, WorkCenter."No.", 1);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);
        StepReport."Ran On Type" := 'Machine Center';
        StepReport."Ran On No." := MachineCenter."No.";

        Helper.Report(StepReport);

        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(RoutingLine.Type::"Work Center", RoutingLine.Type, 'A machine of the planned work center is inside it');
        Assert.AreEqual(WorkCenter."No.", RoutingLine."No.", 'The step stays planned on the work center');
        Assert.AreEqual(MachineCenter."No.", StepReport."Ran On No.", 'The machine is recorded');
    end;

    [Test]
    procedure RanOnOtherWorkCenter_MovesStepFirst()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        OtherWorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        LibraryManufacturing.CreateWorkCenterWithCalendar(OtherWorkCenter);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'p1', 10, true);
        StepReport."Ran On Type" := 'Work Center';
        StepReport."Ran On No." := OtherWorkCenter."No.";

        Helper.Report(StepReport);

        Helper.GetRoutingLine(ProductionOrder, '10', RoutingLine);
        Assert.AreEqual(OtherWorkCenter."No.", RoutingLine."No.", 'The step must sit where it ran');
    end;

    [Test]
    procedure ProductionDate_FollowsPlantZoneAndDayStart()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepReport: Record "ALP Step Report";
    begin
        // 03:30 UTC is 04:30 or 05:30 in Zurich, before the 06:00 day start: the night shift of the day before.
        Helper.SetPostOutput(false);
        Helper.SetClock('W. Europe Standard Time', 060000T);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        Helper.NewReport(StepReport, Helper.StepId(ProductionOrder, '10'), 'night', 10, true);
        StepReport."Period Start" := Helper.Utc(CalcDate('<-1D>', WorkDate()), '21:00:00');
        StepReport."Period End" := Helper.Utc(WorkDate(), '03:30:00');

        Helper.Report(StepReport);

        Assert.AreEqual(CalcDate('<-1D>', WorkDate()), StepReport."Production Date", 'Production date');
        Helper.SetClock('', 0T);
    end;
}
