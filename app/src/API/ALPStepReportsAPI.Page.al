/// <summary>POST a step report, GET the reports of a step. See docs/execution-app-contract.md.</summary>
page 50111 "ALP Step Reports API"
{
    PageType = API;
    Caption = 'Step Reports API';
    APIPublisher = 'alpamayo';
    APIGroup = 'shopfloor';
    APIVersion = 'v1.0';
    EntityName = 'stepReport';
    EntitySetName = 'stepReports';
    SourceTable = "ALP Step Report";
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    InsertAllowed = true;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Records)
            {
                field(id; Rec.SystemId)
                {
                    Caption = 'Id';
                    Editable = false;
                }
                field(eventId; Rec."Event Id")
                {
                    Caption = 'Event Id';
                }
                field(reportKey; Rec."Report Key")
                {
                    Caption = 'Report Key';
                }
                field(stepId; Rec."Step Id")
                {
                    Caption = 'Step Id';
                }
                field(periodStart; Rec."Period Start")
                {
                    Caption = 'Period Start';
                }
                field(periodEnd; Rec."Period End")
                {
                    Caption = 'Period End';
                }
                field(final; Rec.Final)
                {
                    Caption = 'Final';
                }
                field(ranOnType; Rec."Ran On Type")
                {
                    Caption = 'Ran On Type';
                }
                field(ranOnNo; Rec."Ran On No.")
                {
                    Caption = 'Ran On No.';
                }
                field(employeeNo; Rec."Employee No.")
                {
                    Caption = 'Employee No.';
                }
                field(setupMinutes; Rec."Setup Minutes")
                {
                    Caption = 'Setup Minutes';
                }
                field(runMinutes; Rec."Run Minutes")
                {
                    Caption = 'Run Minutes';
                }
                field(outputQuantity; Rec."Output Quantity")
                {
                    Caption = 'Output Quantity';
                }
                field(scrapQuantity; Rec."Scrap Quantity")
                {
                    Caption = 'Scrap Quantity';
                }
                field(scrapCode; Rec."Scrap Code")
                {
                    Caption = 'Scrap Code';
                }
                field(prodOrderNo; Rec."Prod. Order No.")
                {
                    Caption = 'Prod. Order No.';
                    Editable = false;
                }
                field(operationNo; Rec."Operation No.")
                {
                    Caption = 'Operation No.';
                    Editable = false;
                }
                field(productionDate; Rec."Production Date")
                {
                    Caption = 'Production Date';
                    Editable = false;
                }
                field(status; Rec.Status)
                {
                    Caption = 'Status';
                    Editable = false;
                }
                field(result; Rec.Result)
                {
                    Caption = 'Result';
                    Editable = false;
                }
                field(postedOutputQuantity; Rec."Posted Output Quantity")
                {
                    Caption = 'Posted Output Quantity';
                    Editable = false;
                }
                field(postedScrapQuantity; Rec."Posted Scrap Quantity")
                {
                    Caption = 'Posted Scrap Quantity';
                    Editable = false;
                }
                field(postedSetupMinutes; Rec."Posted Setup Minutes")
                {
                    Caption = 'Posted Setup Minutes';
                    Editable = false;
                }
                field(postedRunMinutes; Rec."Posted Run Minutes")
                {
                    Caption = 'Posted Run Minutes';
                    Editable = false;
                }
                field(itemLedgerEntryNo; Rec."Item Ledger Entry No.")
                {
                    Caption = 'Item Ledger Entry No.';
                    Editable = false;
                }
                field(capacityLedgerEntryNo; Rec."Capacity Ledger Entry No.")
                {
                    Caption = 'Capacity Ledger Entry No.';
                    Editable = false;
                }
                field(receivedAt; Rec."Received At")
                {
                    Caption = 'Received At';
                    Editable = false;
                }
            }
        }
    }

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        StepReportSvc: Codeunit "ALP Step Report Svc";
    begin
        StepReportSvc.Process(Rec);
        exit(true);
    end;
}
