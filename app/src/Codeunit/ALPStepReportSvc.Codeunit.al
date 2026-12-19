/// <summary>
/// Processes a step report from the Execution app: what one step produced, scrapped and how long its machine ran
/// in one period. The last report of a step (Final) finishes it.
///
/// Rules (each failure raises an error, so the API answers 400 and nothing is written):
/// - the step must be a released routing line (ALP Step Resolver) and its order must not be on hold;
/// - Period Start and Period End are required, Period End not before Period Start; amounts must not be negative;
/// - a step may be reported before earlier operations are done: the shop floor reports what happened;
/// - a revision of a period may not take back its Final;
/// - with Post Output on, a revision that lowers output or scrap already posted on the last operation is refused:
///   that output is in inventory (lots, consumption, later use), so the Execution app does not allow that correction.
///
/// A repeat of an Event Id is a Duplicate and changes nothing. A new period for a step that is already done is a
/// Duplicate as well: the first finish wins. Two exceptions are processed: a revision of a period, and a further
/// period (not Final) of a step that a report finished, for time entered later for an earlier day.
///
/// A revision keeps the production date of the period it revises, also when the plant clock was set up differently then.
///
/// Where the step ran: a report that names a work or machine center outside the step's planned place moves the
/// step there first, while nothing is booked on it yet. A machine center of the planned work center is inside it:
/// the step stays planned on the work center, and Ran On records the machine.
///
/// With Setup "Post Output" on, the difference between the period's totals and what is already booked for the
/// period posts one output journal line, the same way the standard Production Journal does, on the period's
/// production date (ALP Plant Clock). Finished = yes on the final report sets the routing status to Finished; on the
/// last operation output goes to inventory. With it off, nothing is posted; the facts stay on the routing line.
/// </summary>
codeunit 50101 "ALP Step Report Svc"
{
    var
        StepResolver: Codeunit "ALP Step Resolver";
        PlantClock: Codeunit "ALP Plant Clock";
        OrderOnHoldErr: Label 'Production order %1 is on hold.', Comment = '%1 = order no.';
        NegativeErr: Label 'Quantities and minutes must not be negative.';
        PeriodRequiredErr: Label 'Report Key, Period Start and Period End are required, and Period End must not be before Period Start.';
        FinalTakenBackErr: Label 'The period %1 of step %2 finished the step. A revision cannot take that back.', Comment = '%1 = report key, %2 = step id';
        LastOperationLoweredErr: Label 'Step %1 is the last operation and its output is posted to inventory. Output or scrap already posted cannot be lowered.', Comment = '%1 = step id';
        ProdOrderLineErr: Label 'Step %1 must belong to exactly one production order line, found %2.', Comment = '%1 = step id, %2 = count';
        MinutesUoMErr: Label 'Capacity unit of measure %1 has no time factor.', Comment = '%1 = unit of measure code';

    procedure Process(var StepReport: Record "ALP Step Report")
    var
        Previous: Record "ALP Step Report";
        RoutingLine: Record "Prod. Order Routing Line";
        ProductionOrder: Record "Production Order";
        Setup: Record "ALP Shopfloor Setup";
        HasPrevious: Boolean;
    begin
        StepReport."Received At" := CurrentDateTime();
        if IsDuplicateEvent(StepReport."Event Id") then begin
            MarkDuplicate(StepReport);
            exit;
        end;
        CheckReport(StepReport);

        StepResolver.GetReleasedRoutingLine(StepReport."Step Id", RoutingLine);
        StepReport."Prod. Order No." := RoutingLine."Prod. Order No.";
        StepReport."Routing Reference No." := RoutingLine."Routing Reference No.";
        StepReport."Operation No." := RoutingLine."Operation No.";
        StepReport."Production Date" := PlantClock.PeriodProductionDate(StepReport."Period End");

        HasPrevious := FindActive(StepReport, Previous);
        if HasPrevious then
            StepReport."Production Date" := Previous."Production Date";
        if not HasPrevious and StepResolver.IsDone(RoutingLine) and (StepReport.Final or not IsFinishedByReport(StepReport)) then begin
            MarkDuplicate(StepReport);
            exit;
        end;
        if HasPrevious and Previous.Final and not StepReport.Final then
            Error(FinalTakenBackErr, StepReport."Report Key", StepReport."Step Id");

        ProductionOrder.Get(ProductionOrder.Status::Released, RoutingLine."Prod. Order No.");
        if ProductionOrder."ALP Held" then
            Error(OrderOnHoldErr, ProductionOrder."No.");

        if not HasPrevious then
            MoveWhereItRan(StepReport, RoutingLine);

        if HasPrevious then begin
            StepReport."Posted Setup Minutes" := Previous."Posted Setup Minutes";
            StepReport."Posted Run Minutes" := Previous."Posted Run Minutes";
            StepReport."Posted Output Quantity" := Previous."Posted Output Quantity";
            StepReport."Posted Scrap Quantity" := Previous."Posted Scrap Quantity";
        end;

        StepReport.Result := StepReport.Result::Recorded;
        Setup.GetOrInit();
        if Setup."Post Output" then
            if PostDifference(StepReport, RoutingLine) then
                StepReport.Result := StepReport.Result::Posted;

        if HasPrevious then begin
            Previous.Status := Previous.Status::Superseded;
            Previous.Modify();
        end;
        StepReport.Status := StepReport.Status::Active;
        UpdateRoutingLine(StepReport, RoutingLine);
    end;

    local procedure CheckReport(StepReport: Record "ALP Step Report")
    begin
        if (StepReport."Report Key" = '') or (StepReport."Period Start" = 0DT) or (StepReport."Period End" = 0DT) or
           (StepReport."Period End" < StepReport."Period Start")
        then
            Error(PeriodRequiredErr);
        if (StepReport."Output Quantity" < 0) or (StepReport."Scrap Quantity" < 0) or
           (StepReport."Setup Minutes" < 0) or (StepReport."Run Minutes" < 0)
        then
            Error(NegativeErr);
    end;

    local procedure IsDuplicateEvent(EventId: Text[100]): Boolean
    var
        Existing: Record "ALP Step Report";
    begin
        Existing.SetCurrentKey("Event Id");
        Existing.SetRange("Event Id", EventId);
        Existing.SetFilter(Result, '<>%1', Existing.Result::Duplicate);
        exit(not Existing.IsEmpty());
    end;

    local procedure MarkDuplicate(var StepReport: Record "ALP Step Report")
    begin
        StepReport.Result := StepReport.Result::Duplicate;
        StepReport.Status := StepReport.Status::Superseded;
    end;

    local procedure FindActive(StepReport: Record "ALP Step Report"; var Previous: Record "ALP Step Report"): Boolean
    begin
        Previous.SetCurrentKey("Step Id", "Report Key", Status);
        Previous.SetRange("Step Id", StepReport."Step Id");
        Previous.SetRange("Report Key", StepReport."Report Key");
        Previous.SetRange(Status, Previous.Status::Active);
        exit(Previous.FindLast());
    end;

    local procedure IsFinishedByReport(StepReport: Record "ALP Step Report"): Boolean
    var
        FinalReport: Record "ALP Step Report";
    begin
        FinalReport.SetRange("Step Id", StepReport."Step Id");
        FinalReport.SetRange(Status, FinalReport.Status::Active);
        FinalReport.SetRange(Final, true);
        exit(not FinalReport.IsEmpty());
    end;

    /// <summary>Moves the step where it ran when that is outside its planned place and nothing is booked on it yet.</summary>
    local procedure MoveWhereItRan(StepReport: Record "ALP Step Report"; var RoutingLine: Record "Prod. Order Routing Line")
    var
        StepMoveSvc: Codeunit "ALP Step Move Svc";
        RanOnType: Enum "Capacity Type Routing";
    begin
        if StepReport."Ran On No." = '' then
            exit;
        RanOnType := StepResolver.ParseWorkPlaceType(StepReport."Ran On Type");
        if StepResolver.IsInPlannedPlace(RoutingLine, RanOnType, StepReport."Ran On No.") then
            exit;
        if StepResolver.IsDone(RoutingLine) or StepResolver.HasPostedCapacity(RoutingLine) or HasReports(RoutingLine) then
            exit;
        StepMoveSvc.MoveRoutingLine(RoutingLine, RanOnType, StepReport."Ran On No.");
        RoutingLine.Get(RoutingLine.Status, RoutingLine."Prod. Order No.", RoutingLine."Routing Reference No.", RoutingLine."Routing No.", RoutingLine."Operation No.");
    end;

    local procedure HasReports(RoutingLine: Record "Prod. Order Routing Line"): Boolean
    var
        StepReport: Record "ALP Step Report";
    begin
        StepReport.SetCurrentKey("Prod. Order No.", "Routing Reference No.", "Operation No.", Status);
        StepReport.SetRange("Prod. Order No.", RoutingLine."Prod. Order No.");
        StepReport.SetRange("Routing Reference No.", RoutingLine."Routing Reference No.");
        StepReport.SetRange("Operation No.", RoutingLine."Operation No.");
        StepReport.SetRange(Status, StepReport.Status::Active);
        exit(not StepReport.IsEmpty());
    end;

    /// <summary>Posts what the period adds to (or takes from) what is booked for it. True when a line was posted.</summary>
    local procedure PostDifference(var StepReport: Record "ALP Step Report"; RoutingLine: Record "Prod. Order Routing Line"): Boolean
    var
        OutputDelta: Decimal;
        ScrapDelta: Decimal;
        SetupDelta: Decimal;
        RunDelta: Decimal;
        Finish: Boolean;
    begin
        OutputDelta := StepReport."Output Quantity" - StepReport."Posted Output Quantity";
        ScrapDelta := StepReport."Scrap Quantity" - StepReport."Posted Scrap Quantity";
        SetupDelta := StepReport."Setup Minutes" - StepReport."Posted Setup Minutes";
        RunDelta := StepReport."Run Minutes" - StepReport."Posted Run Minutes";
        Finish := StepReport.Final and (RoutingLine."Routing Status" <> RoutingLine."Routing Status"::Finished);

        if ((OutputDelta < 0) or (ScrapDelta < 0)) and (RoutingLine."Next Operation No." = '') then
            Error(LastOperationLoweredErr, StepReport."Step Id");
        if (OutputDelta = 0) and (ScrapDelta = 0) and (SetupDelta = 0) and (RunDelta = 0) and not Finish then
            exit(false);

        // A line posted as not finished would open a finished operation again.
        PostOutputLine(StepReport, RoutingLine, OutputDelta, ScrapDelta, SetupDelta, RunDelta,
            StepReport.Final or (RoutingLine."Routing Status" = RoutingLine."Routing Status"::Finished));
        StepReport."Posted Output Quantity" := StepReport."Output Quantity";
        StepReport."Posted Scrap Quantity" := StepReport."Scrap Quantity";
        StepReport."Posted Setup Minutes" := StepReport."Setup Minutes";
        StepReport."Posted Run Minutes" := StepReport."Run Minutes";
        exit(true);
    end;

    local procedure PostOutputLine(var StepReport: Record "ALP Step Report"; RoutingLine: Record "Prod. Order Routing Line"; OutputQty: Decimal; ScrapQty: Decimal; SetupMinutes: Decimal; RunMinutes: Decimal; Finished: Boolean)
    var
        ProdOrderLine: Record "Prod. Order Line";
        ItemJnlLine: Record "Item Journal Line";
        SourceCodeSetup: Record "Source Code Setup";
        CapacityLedgerEntry: Record "Capacity Ledger Entry";
        ItemLedgerEntry: Record "Item Ledger Entry";
        ItemJnlPostLine: Codeunit "Item Jnl.-Post Line";
        LineCount: Integer;
    begin
        ProdOrderLine.SetRange(Status, ProdOrderLine.Status::Released);
        ProdOrderLine.SetRange("Prod. Order No.", RoutingLine."Prod. Order No.");
        ProdOrderLine.SetRange("Routing Reference No.", RoutingLine."Routing Reference No.");
        ProdOrderLine.SetRange("Routing No.", RoutingLine."Routing No.");
        LineCount := ProdOrderLine.Count();
        if LineCount <> 1 then
            Error(ProdOrderLineErr, StepReport."Step Id", LineCount);
        ProdOrderLine.FindFirst();

        SourceCodeSetup.Get();

        ItemJnlLine.Init();
        ItemJnlLine.Validate("Posting Date", StepReport."Production Date");
        ItemJnlLine.Validate("Entry Type", ItemJnlLine."Entry Type"::Output);
        ItemJnlLine.Validate("Order Type", ItemJnlLine."Order Type"::Production);
        ItemJnlLine.Validate("Order No.", ProdOrderLine."Prod. Order No.");
        ItemJnlLine.Validate("Order Line No.", ProdOrderLine."Line No.");
        ItemJnlLine.Validate("Item No.", ProdOrderLine."Item No.");
        ItemJnlLine.Validate("Variant Code", ProdOrderLine."Variant Code");
        ItemJnlLine.Validate("Location Code", ProdOrderLine."Location Code");
        ItemJnlLine.Validate("Dimension Set ID", ProdOrderLine."Dimension Set ID");
        if ProdOrderLine."Bin Code" <> '' then
            ItemJnlLine.Validate("Bin Code", ProdOrderLine."Bin Code");
        ItemJnlLine.Validate("Routing No.", ProdOrderLine."Routing No.");
        ItemJnlLine.Validate("Routing Reference No.", ProdOrderLine."Routing Reference No.");
        ItemJnlLine.Validate("Operation No.", RoutingLine."Operation No.");
        ItemJnlLine.Validate("Unit of Measure Code", ProdOrderLine."Unit of Measure Code");
        ItemJnlLine."Document No." := ProdOrderLine."Prod. Order No.";
        ItemJnlLine."Source Code" := SourceCodeSetup."Output Journal";
        ItemJnlLine."Flushing Method" := RoutingLine."Flushing Method";

        ItemJnlLine.Validate("Setup Time", MinutesToCapacityUnits(SetupMinutes, ItemJnlLine."Cap. Unit of Measure Code"));
        ItemJnlLine.Validate("Run Time", MinutesToCapacityUnits(RunMinutes, ItemJnlLine."Cap. Unit of Measure Code"));
        ItemJnlLine.Validate("Starting Time", PlantClock.LocalTime(StepReport."Period Start"));
        ItemJnlLine.Validate("Ending Time", PlantClock.LocalTime(StepReport."Period End"));
        ItemJnlLine.Validate("Output Quantity", OutputQty);
        ItemJnlLine.Validate("Scrap Quantity", ScrapQty);
        if StepReport."Scrap Code" <> '' then
            ItemJnlLine.Validate("Scrap Code", StepReport."Scrap Code");
        ItemJnlLine.Validate(Finished, Finished);

        ItemJnlPostLine.RunWithCheck(ItemJnlLine);

        CapacityLedgerEntry.SetRange("Order Type", CapacityLedgerEntry."Order Type"::Production);
        CapacityLedgerEntry.SetRange("Order No.", RoutingLine."Prod. Order No.");
        CapacityLedgerEntry.SetRange("Routing Reference No.", RoutingLine."Routing Reference No.");
        CapacityLedgerEntry.SetRange("Operation No.", RoutingLine."Operation No.");
        if CapacityLedgerEntry.FindLast() then
            StepReport."Capacity Ledger Entry No." := CapacityLedgerEntry."Entry No.";

        if (RoutingLine."Next Operation No." = '') and (OutputQty <> 0) then begin
            ItemLedgerEntry.SetRange("Entry Type", ItemLedgerEntry."Entry Type"::Output);
            ItemLedgerEntry.SetRange("Order Type", ItemLedgerEntry."Order Type"::Production);
            ItemLedgerEntry.SetRange("Order No.", RoutingLine."Prod. Order No.");
            ItemLedgerEntry.SetRange("Order Line No.", ProdOrderLine."Line No.");
            if ItemLedgerEntry.FindLast() then
                StepReport."Item Ledger Entry No." := ItemLedgerEntry."Entry No.";
        end;
    end;

    /// <summary>Output and scrap on the routing line are the sums over the step's active reports; a final report
    /// marks the step finished.</summary>
    local procedure UpdateRoutingLine(StepReport: Record "ALP Step Report"; var RoutingLine: Record "Prod. Order Routing Line")
    var
        Active: Record "ALP Step Report";
        OutputQty: Decimal;
        ScrapQty: Decimal;
    begin
        RoutingLine.Get(RoutingLine.Status, RoutingLine."Prod. Order No.", RoutingLine."Routing Reference No.", RoutingLine."Routing No.", RoutingLine."Operation No.");
        OutputQty := StepReport."Output Quantity";
        ScrapQty := StepReport."Scrap Quantity";
        Active.SetCurrentKey("Prod. Order No.", "Routing Reference No.", "Operation No.", Status);
        Active.SetRange("Prod. Order No.", RoutingLine."Prod. Order No.");
        Active.SetRange("Routing Reference No.", RoutingLine."Routing Reference No.");
        Active.SetRange("Operation No.", RoutingLine."Operation No.");
        Active.SetRange(Status, Active.Status::Active);
        if Active.FindSet() then
            repeat
                OutputQty += Active."Output Quantity";
                ScrapQty += Active."Scrap Quantity";
            until Active.Next() = 0;
        RoutingLine."ALP Output Qty." := OutputQty;
        RoutingLine."ALP Scrap Qty." := ScrapQty;
        if StepReport.Final then begin
            RoutingLine."ALP Exec. Finished" := true;
            RoutingLine."ALP Exec. Finished At" := StepReport."Period End";
            RoutingLine."ALP Finished By" := StepReport."Employee No.";
        end;
        RoutingLine.Modify(false);
    end;

    local procedure MinutesToCapacityUnits(Minutes: Decimal; CapUnitOfMeasureCode: Code[10]): Decimal
    var
        ShopCalendarMgt: Codeunit "Shop Calendar Management";
        TimeFactor: Decimal;
    begin
        if Minutes = 0 then
            exit(0);
        TimeFactor := ShopCalendarMgt.TimeFactor(CapUnitOfMeasureCode);
        if TimeFactor = 0 then
            Error(MinutesUoMErr, CapUnitOfMeasureCode);
        exit(Round(Minutes * 60000 / TimeFactor, 0.00001));
    end;
}
