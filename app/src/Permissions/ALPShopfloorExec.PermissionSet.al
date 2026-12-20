/// <summary>
/// For the Execution app's integration user (Entra app). Together with ALP Shopfloor View it covers reading the
/// order book and every write of the Execution app, next to D365 BASIC. Moving a step lets Business Central schedule
/// the order again, which the planning tables below are for. Posting output (Setup: Post Output) additionally needs the
/// standard permissions to post output journals, for example D365 MFG, EDIT / D365 BUS FULL ACCESS.
/// </summary>
permissionset 50041 "ALP Shopfloor Exec"
{
    Caption = 'ALP Shopfloor Exec';
    Assignable = true;
    IncludedPermissionSets = "ALP Shopfloor View";

    Permissions =
        tabledata "ALP Shopfloor Setup" = RI,
        tabledata "ALP Step Report" = RIM,
        tabledata "ALP Person Time Entry" = RIM,
        tabledata "ALP Order Note" = RID,
        tabledata "ALP Step Move" = RI,
        tabledata "Production Order" = RM,
        tabledata "Prod. Order Line" = RM,
        tabledata "Prod. Order Routing Line" = RM,
        tabledata "Prod. Order Capacity Need" = RIMD,
        tabledata "Prod. Order Component" = RM,
        tabledata "Reservation Entry" = RIMD,
        tabledata "Calendar Entry" = R,
        tabledata "Calendar Absence Entry" = R,
        tabledata "Manufacturing Setup" = R,
        tabledata "Capacity Constrained Resource" = R,
        tabledata "Shop Calendar Holiday" = R,
        tabledata "Stockkeeping Unit" = R,
        tabledata Location = R,
        tabledata Vendor = R,
        tabledata "Requisition Line" = R,
        tabledata "Action Message Entry" = RIMD,
        tabledata "Prod. Order Routing Tool" = RIMD,
        tabledata "Prod. Order Routing Personnel" = RIMD,
        tabledata "Prod. Order Rtng Qlty Meas." = RIMD,
        tabledata "Prod. Order Rtng Comment Line" = RIMD,
        tabledata "Record Link" = RIMD,
        tabledata Employee = R,
        tabledata Scrap = R,
        tabledata "Capacity Ledger Entry" = R,
        tabledata "Item Ledger Entry" = R,
        tabledata "Source Code Setup" = R,
        codeunit "ALP Step Report Svc" = X,
        codeunit "ALP Person Time Svc" = X,
        codeunit "ALP Order Note Svc" = X,
        codeunit "ALP Step Move Svc" = X,
        page "ALP Step Reports API" = X,
        page "ALP Person Times API" = X,
        page "ALP Order Notes API" = X,
        page "ALP Step Moves API" = X,
        page "ALP Step Plans API" = X;
}
