/// <summary>
/// Log of step reports from the Execution app: what a step produced and how long its machine ran in one period
/// (a shift, a production day, or the whole step when the plant reports at the finish only). One row per received
/// command, including idempotent repeats (Result = Duplicate), so every call is traceable.
/// A period is revised by sending it again under the same Report Key with a new Event Id: the earlier row becomes
/// Superseded, and with Post Output on only the difference is posted, on the period's production date.
/// The Posted fields hold what is booked for the period after the row, so a later revision posts against them.
/// </summary>
table 50105 "ALP Step Report"
{
    Caption = 'Step Report';
    DataClassification = CustomerContent;
    LookupPageId = "ALP Step Reports";
    DrillDownPageId = "ALP Step Reports";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
            DataClassification = SystemMetadata;
        }
        field(2; "Event Id"; Text[100])
        {
            Caption = 'Event Id';
            DataClassification = SystemMetadata;
        }
        field(3; "Report Key"; Text[100])
        {
            Caption = 'Report Key';
            DataClassification = SystemMetadata;
        }
        field(4; "Step Id"; Text[100])
        {
            Caption = 'Step Id';
        }
        field(5; "Prod. Order No."; Code[20])
        {
            Caption = 'Prod. Order No.';
            TableRelation = "Production Order"."No." where(Status = filter(Released | Finished));
            ValidateTableRelation = false;
        }
        field(6; "Routing Reference No."; Integer)
        {
            Caption = 'Routing Reference No.';
        }
        field(7; "Operation No."; Code[10])
        {
            Caption = 'Operation No.';
        }
        field(8; "Period Start"; DateTime)
        {
            Caption = 'Period Start';
        }
        field(9; "Period End"; DateTime)
        {
            Caption = 'Period End';
        }
        field(10; "Production Date"; Date)
        {
            Caption = 'Production Date';
        }
        field(11; Final; Boolean)
        {
            Caption = 'Final';
        }
        field(12; "Ran On Type"; Text[20])
        {
            Caption = 'Ran On Type';
        }
        field(13; "Ran On No."; Code[20])
        {
            Caption = 'Ran On No.';
        }
        field(14; "Employee No."; Code[20])
        {
            Caption = 'Employee No.';
            TableRelation = Employee;
        }
        field(15; "Setup Minutes"; Decimal)
        {
            Caption = 'Setup Minutes';
            DecimalPlaces = 0 : 2;
        }
        field(16; "Run Minutes"; Decimal)
        {
            Caption = 'Run Minutes';
            DecimalPlaces = 0 : 2;
        }
        field(17; "Output Quantity"; Decimal)
        {
            Caption = 'Output Quantity';
            DecimalPlaces = 0 : 5;
        }
        field(18; "Scrap Quantity"; Decimal)
        {
            Caption = 'Scrap Quantity';
            DecimalPlaces = 0 : 5;
        }
        field(19; "Scrap Code"; Code[10])
        {
            Caption = 'Scrap Code';
            TableRelation = Scrap;
        }
        field(20; Status; Enum "ALP Step Report Status")
        {
            Caption = 'Status';
            DataClassification = SystemMetadata;
        }
        field(21; Result; Enum "ALP Command Result")
        {
            Caption = 'Result';
            DataClassification = SystemMetadata;
        }
        field(22; "Posted Setup Minutes"; Decimal)
        {
            Caption = 'Posted Setup Minutes';
            DecimalPlaces = 0 : 2;
        }
        field(23; "Posted Run Minutes"; Decimal)
        {
            Caption = 'Posted Run Minutes';
            DecimalPlaces = 0 : 2;
        }
        field(24; "Posted Output Quantity"; Decimal)
        {
            Caption = 'Posted Output Quantity';
            DecimalPlaces = 0 : 5;
        }
        field(25; "Posted Scrap Quantity"; Decimal)
        {
            Caption = 'Posted Scrap Quantity';
            DecimalPlaces = 0 : 5;
        }
        field(26; "Item Ledger Entry No."; Integer)
        {
            Caption = 'Item Ledger Entry No.';
            DataClassification = SystemMetadata;
        }
        field(27; "Capacity Ledger Entry No."; Integer)
        {
            Caption = 'Capacity Ledger Entry No.';
            DataClassification = SystemMetadata;
        }
        field(28; "Received At"; DateTime)
        {
            Caption = 'Received At';
            DataClassification = SystemMetadata;
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(EventId; "Event Id")
        {
        }
        key(Report; "Step Id", "Report Key", Status)
        {
        }
        key(Step; "Prod. Order No.", "Routing Reference No.", "Operation No.", Status)
        {
        }
    }
}
