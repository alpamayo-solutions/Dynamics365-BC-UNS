/// <summary>Creates the minimal manufacturing setup the tests need: a released order with a two-step routing.</summary>
codeunit 50150 "ALP Test Helper"
{
    var
        LibraryManufacturing: Codeunit "Library - Manufacturing";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryHumanResource: Codeunit "Library - Human Resource";

    procedure CreateReleasedOrderTwoSteps(var ProductionOrder: Record "Production Order"; var WorkCenter: Record "Work Center"; Quantity: Decimal)
    var
        Item: Record Item;
        RoutingHeader: Record "Routing Header";
        RoutingLine: Record "Routing Line";
    begin
        LibraryManufacturing.CreateWorkCenterWithCalendar(WorkCenter);
        LibraryManufacturing.CreateRoutingHeader(RoutingHeader, RoutingHeader.Type::Serial);
        LibraryManufacturing.CreateRoutingLine(RoutingHeader, RoutingLine, '', '10', RoutingLine.Type::"Work Center", WorkCenter."No.");
        RoutingLine.Validate("Setup Time", 15);
        RoutingLine.Validate("Run Time", 2);
        RoutingLine.Modify(true);
        LibraryManufacturing.CreateRoutingLine(RoutingHeader, RoutingLine, '', '20', RoutingLine.Type::"Work Center", WorkCenter."No.");
        LibraryManufacturing.UpdateRoutingStatus(RoutingHeader, RoutingHeader.Status::Certified);

        LibraryInventory.CreateItem(Item);
        Item.Validate("Replenishment System", Item."Replenishment System"::"Prod. Order");
        Item.Validate("Routing No.", RoutingHeader."No.");
        Item.Modify(true);

        LibraryManufacturing.CreateProductionOrder(ProductionOrder, ProductionOrder.Status::Released, ProductionOrder."Source Type"::Item, Item."No.", Quantity);
        LibraryManufacturing.RefreshProdOrder(ProductionOrder, false, true, true, true, false);
    end;

    procedure GetRoutingLine(ProductionOrder: Record "Production Order"; OperationNo: Code[10]; var RoutingLine: Record "Prod. Order Routing Line")
    begin
        RoutingLine.SetRange(Status, ProductionOrder.Status);
        RoutingLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        RoutingLine.SetRange("Operation No.", OperationNo);
        RoutingLine.FindFirst();
    end;

    procedure StepId(ProductionOrder: Record "Production Order"; OperationNo: Code[10]): Text[100]
    var
        RoutingLine: Record "Prod. Order Routing Line";
        StepResolver: Codeunit "ALP Step Resolver";
    begin
        GetRoutingLine(ProductionOrder, OperationNo, RoutingLine);
        exit(StepResolver.FormatStepId(RoutingLine));
    end;

    procedure CreateEmployee(): Code[20]
    var
        Employee: Record Employee;
    begin
        LibraryHumanResource.CreateEmployee(Employee);
        exit(Employee."No.");
    end;

    procedure SetPostOutput(PostOutput: Boolean)
    var
        Setup: Record "ALP Shopfloor Setup";
    begin
        Setup.GetOrInit();
        Setup."Post Output" := PostOutput;
        Setup.Modify();
    end;

    /// <summary>Sets the plant clock. Tests that change it set it back with SetClock('', 0T).</summary>
    procedure SetClock(TimeZoneId: Text[180]; DayStart: Time)
    var
        Setup: Record "ALP Shopfloor Setup";
    begin
        Setup.GetOrInit();
        Setup."Time Zone" := TimeZoneId;
        Setup."Production Day Starts At" := DayStart;
        Setup.Modify();
    end;

    /// <summary>A UTC instant, independent of the session's time zone. TimeText is "hh:mm:ss".</summary>
    procedure Utc(OnDate: Date; TimeText: Text): DateTime
    var
        Result: DateTime;
    begin
        Evaluate(Result, Format(OnDate, 0, 9) + 'T' + TimeText + 'Z', 9);
        exit(Result);
    end;

    /// <summary>A report of the period 08:00 to 09:00 UTC on the work date, with 10 setup and 50 run minutes.</summary>
    procedure NewReport(var StepReport: Record "ALP Step Report"; StepIdValue: Text[100]; ReportKey: Text[100]; OutputQty: Decimal; IsFinal: Boolean)
    begin
        Clear(StepReport);
        StepReport."Event Id" := CopyStr(Format(CreateGuid()), 1, MaxStrLen(StepReport."Event Id"));
        StepReport."Report Key" := ReportKey;
        StepReport."Step Id" := StepIdValue;
        StepReport."Period Start" := Utc(WorkDate(), '08:00:00');
        StepReport."Period End" := Utc(WorkDate(), '09:00:00');
        StepReport."Run Minutes" := 50;
        StepReport."Setup Minutes" := 10;
        StepReport."Output Quantity" := OutputQty;
        StepReport.Final := IsFinal;
    end;

    /// <summary>A revision of a report: the same period and key under a new event id.</summary>
    procedure Revise(var Revision: Record "ALP Step Report"; Original: Record "ALP Step Report")
    begin
        Revision := Original;
        Revision."Entry No." := 0;
        Revision."Event Id" := CopyStr(Format(CreateGuid()), 1, MaxStrLen(Revision."Event Id"));
    end;

    /// <summary>Runs a command the way the API page does: process, then insert.</summary>
    procedure Report(var StepReport: Record "ALP Step Report")
    var
        StepReportSvc: Codeunit "ALP Step Report Svc";
    begin
        StepReportSvc.Process(StepReport);
        StepReport.Insert(true);
    end;

    /// <summary>Finishes a step with one final report.</summary>
    procedure FinishStep(ProductionOrder: Record "Production Order"; OperationNo: Code[10]; OutputQty: Decimal)
    var
        StepReport: Record "ALP Step Report";
    begin
        NewReport(StepReport, StepId(ProductionOrder, OperationNo), 'final', OutputQty, true);
        Report(StepReport);
    end;
}
