codeunit 50155 "ALP Step Move Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit Assert;
        Helper: Codeunit "ALP Test Helper";
        LibraryManufacturing: Codeunit "Library - Manufacturing";

    local procedure Move(var StepMove: Record "ALP Step Move"; StepId: Text[100]; ToType: Text[20]; ToNo: Code[20])
    var
        StepMoveSvc: Codeunit "ALP Step Move Svc";
    begin
        Clear(StepMove);
        StepMove."Event Id" := CopyStr(Format(CreateGuid()), 1, 100);
        StepMove."Step Id" := StepId;
        StepMove."To Type" := ToType;
        StepMove."To No." := ToNo;
        StepMoveSvc.Process(StepMove);
        StepMove.Insert(true);
    end;

    [Test]
    procedure Move_NotStartedStep_ChangesWorkPlace()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        OtherWorkCenter: Record "Work Center";
        StepMove: Record "ALP Step Move";
        RoutingLine: Record "Prod. Order Routing Line";
        Operation: Text[100];
    begin
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        LibraryManufacturing.CreateWorkCenterWithCalendar(OtherWorkCenter);
        Helper.GetRoutingLine(ProductionOrder, '20', RoutingLine);
        RoutingLine.Description := 'Conching';
        RoutingLine.Modify(true);
        Operation := RoutingLine.Description;

        Move(StepMove, Helper.StepId(ProductionOrder, '20'), 'Work Center', OtherWorkCenter."No.");

        Assert.AreEqual(StepMove.Result::Recorded, StepMove.Result, 'Result');
        Assert.AreEqual(WorkCenter."No.", StepMove."From No.", 'From');
        Helper.GetRoutingLine(ProductionOrder, '20', RoutingLine);
        Assert.AreEqual(OtherWorkCenter."No.", RoutingLine."No.", 'Step moved');
        Assert.AreEqual(Operation, RoutingLine.Description, 'The operation keeps its name');
    end;

    [Test]
    procedure Move_KeepsTheDueDateOfTheOrderAndItsLine()
    var
        ProductionOrder: Record "Production Order";
        ProdOrderLine: Record "Prod. Order Line";
        WorkCenter: Record "Work Center";
        OtherWorkCenter: Record "Work Center";
        StepMove: Record "ALP Step Move";
        Promised: Date;
    begin
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        LibraryManufacturing.CreateWorkCenterWithCalendar(OtherWorkCenter);
        // The order is promised ten days after it ends: rescheduling would pull the due date to its end.
        FindLine(ProductionOrder, ProdOrderLine);
        Promised := ProdOrderLine."Ending Date" + 10;
        ProdOrderLine."Due Date" := Promised;
        ProdOrderLine.Modify();
        ProductionOrder.Find();
        ProductionOrder."Due Date" := Promised;
        ProductionOrder.Modify();

        Move(StepMove, Helper.StepId(ProductionOrder, '10'), 'Work Center', OtherWorkCenter."No.");
        Move(StepMove, Helper.StepId(ProductionOrder, '20'), 'Work Center', OtherWorkCenter."No.");

        ProductionOrder.Find();
        FindLine(ProductionOrder, ProdOrderLine);
        Assert.AreEqual(Promised, ProdOrderLine."Due Date", 'Due date of the line');
        Assert.AreEqual(Promised, ProductionOrder."Due Date", 'Due date of the order');
    end;

    local procedure FindLine(ProductionOrder: Record "Production Order"; var ProdOrderLine: Record "Prod. Order Line")
    begin
        ProdOrderLine.SetRange(Status, ProductionOrder.Status);
        ProdOrderLine.SetRange("Prod. Order No.", ProductionOrder."No.");
        ProdOrderLine.FindFirst();
    end;

    [Test]
    procedure Move_FinishedStep_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        OtherWorkCenter: Record "Work Center";
        StepMove: Record "ALP Step Move";
    begin
        Helper.SetPostOutput(false);
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        LibraryManufacturing.CreateWorkCenterWithCalendar(OtherWorkCenter);
        Helper.FinishStep(ProductionOrder, '10', 10);

        asserterror Move(StepMove, Helper.StepId(ProductionOrder, '10'), 'Work Center', OtherWorkCenter."No.");

        Assert.ExpectedError('cannot move');
    end;

    [Test]
    procedure Move_UnknownType_IsRefused()
    var
        ProductionOrder: Record "Production Order";
        WorkCenter: Record "Work Center";
        StepMove: Record "ALP Step Move";
    begin
        Helper.CreateReleasedOrderTwoSteps(ProductionOrder, WorkCenter, 10);
        asserterror Move(StepMove, Helper.StepId(ProductionOrder, '20'), 'Workstation', WorkCenter."No.");
        Assert.ExpectedError('is not supported');
    end;
}
