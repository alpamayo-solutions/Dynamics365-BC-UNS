/// <summary>
/// Company-wide settings for the Execution app integration. The Execution app reads them through the
/// shopfloorSetup API, so Business Central is the one place that defines the plant's clock and periods.
/// Post Output is off by default: the extension then only records execution facts and never posts.
/// When on, a step report posts an output journal line (see ALP Step Report Svc).
/// </summary>
table 50100 "ALP Shopfloor Setup"
{
    Caption = 'Shopfloor Execution Setup';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            DataClassification = SystemMetadata;
        }
        field(2; "Post Output"; Boolean)
        {
            Caption = 'Post Output';
        }
        field(3; "Time Zone"; Text[180])
        {
            Caption = 'Time Zone';

            // "Time Zone" is keyed by a number, so BC cannot check its ID through a table relation.
            trigger OnValidate()
            var
                TimeZoneSelection: Codeunit "Time Zone Selection";
            begin
                if "Time Zone" <> '' then
                    TimeZoneSelection.ValidateTimeZone("Time Zone");
            end;

            trigger OnLookup()
            var
                TimeZoneSelection: Codeunit "Time Zone Selection";
                TimeZoneId: Text[180];
            begin
                TimeZoneId := "Time Zone";
                if TimeZoneSelection.LookupTimeZone(TimeZoneId) then
                    Validate("Time Zone", TimeZoneId);
            end;
        }
        field(4; "Production Day Starts At"; Time)
        {
            Caption = 'Production Day Starts At';
        }
        field(5; "Plant Shop Calendar"; Code[10])
        {
            Caption = 'Plant Shop Calendar';
            TableRelation = "Shop Calendar";
        }
        field(6; "Person Time Split"; Enum "ALP Period Boundary")
        {
            Caption = 'Person Time Split';
        }
        field(7; "Interim Output"; Enum "ALP Period Boundary")
        {
            Caption = 'Interim Output';
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }

    /// <summary>Reads the setup. The first read creates it, with the time zone of the user who opens it.</summary>
    procedure GetOrInit()
    var
        UserPersonalization: Record "User Personalization";
    begin
        if Get() then
            exit;
        Init();
        "Production Day Starts At" := 000000T;
        if UserPersonalization.Get(UserSecurityId()) then
            "Time Zone" := UserPersonalization."Time Zone";
        Insert();
    end;
}
