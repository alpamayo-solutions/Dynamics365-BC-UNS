page 50100 "ALP Shopfloor Setup"
{
    PageType = Card;
    Caption = 'Shopfloor Execution Setup';
    SourceTable = "ALP Shopfloor Setup";
    UsageCategory = Administration;
    ApplicationArea = Manufacturing;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("Post Output"; Rec."Post Output")
                {
                    ApplicationArea = Manufacturing;
                    ToolTip = 'Specifies whether a step report from the PREKIT Execution app posts an output journal line (output, scrap, setup and run time; finished on the step''s last report). When off, the facts are only recorded and nothing is posted.';
                }
                field("Interim Output"; Rec."Interim Output")
                {
                    ApplicationArea = Manufacturing;
                    ToolTip = 'Specifies whether a step that runs across periods is reported at the end of each period (calendar day, production day or shift), not only when it finishes. With Post Output on, each period posts its output on its production date, with Finished = no until the step finishes.';
                }
            }
            group(Clock)
            {
                Caption = 'Plant Clock';

                field("Time Zone"; Rec."Time Zone")
                {
                    ApplicationArea = Manufacturing;
                    ToolTip = 'Specifies the plant''s time zone. Posting dates, journal times, production dates and the Execution app''s shifts follow it, whatever time zone the integration user has.';
                }
                field("Production Day Starts At"; Rec."Production Day Starts At")
                {
                    ApplicationArea = Manufacturing;
                    ToolTip = 'Specifies when a production day starts, for example 06:00: a night shift until 06:00 then belongs to the production day it started on. Blank means midnight.';
                }
                field("Plant Shop Calendar"; Rec."Plant Shop Calendar")
                {
                    ApplicationArea = Manufacturing;
                    ToolTip = 'Specifies the shop calendar whose shifts the Execution app uses for plant-wide reports. Each work center uses its own shop calendar; a machine center uses its work center''s.';
                }
                field("Person Time Split"; Rec."Person Time Split")
                {
                    ApplicationArea = Manufacturing;
                    ToolTip = 'Specifies where the Execution app cuts person time: at midnight, at the production day start, or at shift ends. Each slice then belongs to one day or shift.';
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.GetOrInit();
    end;
}
