/// <summary>
/// Moves a step (released routing line) to another work or machine center.
/// Only a step that has not started is moved: no capacity posted, not finished. Otherwise the move is refused,
/// because time already booked on the old center would no longer match the routing.
/// The move uses the standard field validation of the routing line, so Business Central recalculates
/// the line exactly as when a planner changes it by hand. Only the description stays: that validation
/// copies the new center's name into it, but the operation is the same one, now done elsewhere.
/// The Due Date stays as well: it is what was promised, and a move on the shop floor does not change that.
/// Starting and ending dates follow the new center.
/// </summary>
codeunit 50104 "ALP Step Move Svc"
{
    var
        StepResolver: Codeunit "ALP Step Resolver";
        StepStartedErr: Label 'Step %1 cannot move: it is finished or has posted capacity.', Comment = '%1 = step id';
        BlockedErr: Label '%1 %2 is blocked.', Comment = '%1 = table caption, %2 = no.';

    procedure Process(var StepMove: Record "ALP Step Move")
    var
        Existing: Record "ALP Step Move";
        RoutingLine: Record "Prod. Order Routing Line";
        ToType: Enum "Capacity Type Routing";
    begin
        StepMove."Received At" := CurrentDateTime();
        Existing.SetRange("Event Id", StepMove."Event Id");
        Existing.SetFilter(Result, '<>%1', Existing.Result::Duplicate);
        if not Existing.IsEmpty() then begin
            StepMove.Result := StepMove.Result::Duplicate;
            exit;
        end;

        StepResolver.GetReleasedRoutingLine(StepMove."Step Id", RoutingLine);
        ToType := StepResolver.ParseWorkPlaceType(StepMove."To Type");
        StepMove."From Type" := CopyStr(Format(RoutingLine.Type), 1, MaxStrLen(StepMove."From Type"));
        StepMove."From No." := RoutingLine."No.";
        if (RoutingLine.Type = ToType) and (RoutingLine."No." = StepMove."To No.") then begin
            StepMove.Result := StepMove.Result::Duplicate;
            exit;
        end;
        MoveRoutingLine(RoutingLine, ToType, StepMove."To No.");
        StepMove.Result := StepMove.Result::Recorded;
    end;

    procedure MoveRoutingLine(var RoutingLine: Record "Prod. Order Routing Line"; ToType: Enum "Capacity Type Routing"; ToNo: Code[20])
    var
        WorkCenter: Record "Work Center";
        MachineCenter: Record "Machine Center";
        ProductionOrder: Record "Production Order";
        Operation: Text[100];
        OrderDueDate: Date;
        LineDueDates: Dictionary of [Integer, Date];
    begin
        if StepResolver.IsDone(RoutingLine) or StepResolver.HasPostedCapacity(RoutingLine) then
            Error(StepStartedErr, StepResolver.FormatStepId(RoutingLine));

        case ToType of
            ToType::"Work Center":
                begin
                    WorkCenter.Get(ToNo);
                    if WorkCenter.Blocked then
                        Error(BlockedErr, WorkCenter.TableCaption(), ToNo);
                end;
            ToType::"Machine Center":
                begin
                    MachineCenter.Get(ToNo);
                    if MachineCenter.Blocked then
                        Error(BlockedErr, MachineCenter.TableCaption(), ToNo);
                end;
        end;

        ProductionOrder.Get(RoutingLine.Status, RoutingLine."Prod. Order No.");
        OrderDueDate := ProductionOrder."Due Date";
        LineDueDates := GetLineDueDates(RoutingLine);

        Operation := RoutingLine.Description;
        RoutingLine.Validate(Type, ToType);
        RoutingLine.Validate("No.", ToNo);
        RoutingLine.Description := Operation;
        RoutingLine.Modify(true);

        KeepDueDates(RoutingLine, OrderDueDate, LineDueDates);
    end;

    local procedure GetLineDueDates(RoutingLine: Record "Prod. Order Routing Line") LineDueDates: Dictionary of [Integer, Date]
    var
        ProdOrderLine: Record "Prod. Order Line";
    begin
        ProdOrderLine.SetRange(Status, RoutingLine.Status);
        ProdOrderLine.SetRange("Prod. Order No.", RoutingLine."Prod. Order No.");
        if ProdOrderLine.FindSet() then
            repeat
                LineDueDates.Add(ProdOrderLine."Line No.", ProdOrderLine."Due Date");
            until ProdOrderLine.Next() = 0;
    end;

    /// <summary>
    /// Writes the due dates back without validation: validating one would schedule the order again from it.
    /// </summary>
    local procedure KeepDueDates(RoutingLine: Record "Prod. Order Routing Line"; OrderDueDate: Date; LineDueDates: Dictionary of [Integer, Date])
    var
        ProductionOrder: Record "Production Order";
        ProdOrderLine: Record "Prod. Order Line";
        LineNo: Integer;
    begin
        foreach LineNo in LineDueDates.Keys() do
            if ProdOrderLine.Get(RoutingLine.Status, RoutingLine."Prod. Order No.", LineNo) then
                if ProdOrderLine."Due Date" <> LineDueDates.Get(LineNo) then begin
                    ProdOrderLine."Due Date" := LineDueDates.Get(LineNo);
                    ProdOrderLine.Modify();
                end;

        ProductionOrder.Get(RoutingLine.Status, RoutingLine."Prod. Order No.");
        if ProductionOrder."Due Date" <> OrderDueDate then begin
            ProductionOrder."Due Date" := OrderDueDate;
            ProductionOrder.Modify();
        end;
    end;
}
