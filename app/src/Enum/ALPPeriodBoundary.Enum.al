/// <summary>Where the Execution app cuts time and output into periods (Shopfloor Execution Setup).</summary>
enum 50102 "ALP Period Boundary"
{
    Extensible = false;

    value(0; None)
    {
        Caption = 'None';
    }
    value(1; "Calendar Day")
    {
        Caption = 'Calendar Day';
    }
    value(2; "Production Day")
    {
        Caption = 'Production Day';
    }
    value(3; Shift)
    {
        Caption = 'Shift';
    }
}
