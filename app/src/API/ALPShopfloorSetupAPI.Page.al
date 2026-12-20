/// <summary>
/// GET the plant's execution settings: posting mode, clock (time zone, production day start), the plant's shop
/// calendar, where person time and interim output are cut, and the dates the integration user may post on.
/// The Execution app takes its clock and periods from here. See docs/execution-app-contract.md.
/// </summary>
page 50116 "ALP Shopfloor Setup API"
{
    PageType = API;
    Caption = 'Shopfloor Setup API';
    APIPublisher = 'alpamayo';
    APIGroup = 'shopfloor';
    APIVersion = 'v1.0';
    EntityName = 'shopfloorSetup';
    EntitySetName = 'shopfloorSetup';
    SourceTable = "ALP Shopfloor Setup";
    ODataKeyFields = SystemId;
    Editable = false;
    InsertAllowed = false;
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
                }
                field(postOutput; Rec."Post Output")
                {
                    Caption = 'Post Output';
                }
                field(timeZone; Rec."Time Zone")
                {
                    Caption = 'Time Zone';
                }
                field(productionDayStartsAt; Rec."Production Day Starts At")
                {
                    Caption = 'Production Day Starts At';
                }
                field(plantShopCalendarCode; Rec."Plant Shop Calendar")
                {
                    Caption = 'Plant Shop Calendar';
                }
                field(personTimeSplit; Rec."Person Time Split")
                {
                    Caption = 'Person Time Split';
                }
                field(interimOutput; Rec."Interim Output")
                {
                    Caption = 'Interim Output';
                }
                field(allowPostingFrom; AllowPostingFrom)
                {
                    Caption = 'Allow Posting From';
                }
                field(allowPostingTo; AllowPostingTo)
                {
                    Caption = 'Allow Posting To';
                }
            }
        }
    }

    var
        AllowPostingFrom: Date;
        AllowPostingTo: Date;

    trigger OnOpenPage()
    var
        Setup: Record "ALP Shopfloor Setup";
    begin
        Setup.GetOrInit();
    end;

    trigger OnAfterGetRecord()
    var
        PlantClock: Codeunit "ALP Plant Clock";
    begin
        PlantClock.AllowedPostingRange(AllowPostingFrom, AllowPostingTo);
    end;
}
