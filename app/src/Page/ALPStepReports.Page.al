page 50101 "ALP Step Reports"
{
    PageType = List;
    Caption = 'Execution Step Reports';
    SourceTable = "ALP Step Report";
    UsageCategory = History;
    ApplicationArea = Manufacturing;
    Editable = false;
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Prod. Order No."; Rec."Prod. Order No.")
                {
                    ToolTip = 'Specifies the production order.';
                }
                field("Operation No."; Rec."Operation No.")
                {
                    ToolTip = 'Specifies the operation.';
                }
                field("Production Date"; Rec."Production Date")
                {
                    ToolTip = 'Specifies the production date of the period, which is the posting date when the report posts.';
                }
                field("Period Start"; Rec."Period Start")
                {
                    ToolTip = 'Specifies when the reported period started.';
                }
                field("Period End"; Rec."Period End")
                {
                    ToolTip = 'Specifies when the reported period ended.';
                }
                field(Final; Rec.Final)
                {
                    ToolTip = 'Specifies whether this report finished the step.';
                }
                field("Output Quantity"; Rec."Output Quantity")
                {
                    ToolTip = 'Specifies the good quantity of the period.';
                }
                field("Scrap Quantity"; Rec."Scrap Quantity")
                {
                    ToolTip = 'Specifies the scrap quantity of the period.';
                }
                field("Setup Minutes"; Rec."Setup Minutes")
                {
                    ToolTip = 'Specifies the setup minutes of the period.';
                }
                field("Run Minutes"; Rec."Run Minutes")
                {
                    ToolTip = 'Specifies the machine run minutes of the period.';
                }
                field("Ran On Type"; Rec."Ran On Type")
                {
                    ToolTip = 'Specifies whether the step ran on a work center or a machine center.';
                }
                field("Ran On No."; Rec."Ran On No.")
                {
                    ToolTip = 'Specifies the work or machine center the step ran on.';
                }
                field("Employee No."; Rec."Employee No.")
                {
                    ToolTip = 'Specifies who finished the step.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies whether the report is the current one for its period or was superseded by a correction.';
                }
                field(Result; Rec.Result)
                {
                    ToolTip = 'Specifies whether the report was recorded, posted, or was a repeat.';
                }
                field("Posted Output Quantity"; Rec."Posted Output Quantity")
                {
                    ToolTip = 'Specifies the output booked for the period after this report.';
                }
                field("Capacity Ledger Entry No."; Rec."Capacity Ledger Entry No.")
                {
                    ToolTip = 'Specifies the capacity ledger entry the report posted.';
                }
                field("Item Ledger Entry No."; Rec."Item Ledger Entry No.")
                {
                    ToolTip = 'Specifies the item ledger entry the report posted on the last operation.';
                }
                field("Report Key"; Rec."Report Key")
                {
                    ToolTip = 'Specifies the period the report belongs to. Corrections of a period carry the same key.';
                }
                field("Event Id"; Rec."Event Id")
                {
                    ToolTip = 'Specifies the Execution app event that sent the report.';
                }
                field("Received At"; Rec."Received At")
                {
                    ToolTip = 'Specifies when Business Central received the report.';
                }
            }
        }
    }
}
