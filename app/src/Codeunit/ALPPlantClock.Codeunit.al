/// <summary>
/// The plant's clock: local date and time in the setup's time zone, and the production date.
/// Business Central keeps every DateTime in UTC and shows it in the session user's time zone; DT2Date and DT2Time
/// follow that session zone. The Execution app writes through an integration user whose zone is not the plant's,
/// so every date and time this extension derives from a DateTime goes through this codeunit instead.
/// A production day starts at Production Day Starts At (00:00 when blank): with 06:00, 05:59 on 16 December
/// belongs to the production date 15 December.
/// </summary>
codeunit 50106 "ALP Plant Clock"
{
    var
        Setup: Record "ALP Shopfloor Setup";
        SetupRead: Boolean;

    /// <summary>The wall-clock reading in the plant's zone, as a DateTime value to take date and time parts from.</summary>
    procedure LocalDateTime(At: DateTime): DateTime
    var
        TimeZone: Codeunit "Time Zone";
    begin
        ReadSetup();
        if Setup."Time Zone" = '' then
            exit(At);
        exit(At + TimeZone.GetTimezoneOffset(At, Setup."Time Zone"));
    end;

    procedure LocalDate(At: DateTime): Date
    begin
        exit(DatePart(LocalDateTime(At)));
    end;

    procedure LocalTime(At: DateTime): Time
    begin
        exit(TimePart(LocalDateTime(At)));
    end;

    /// <summary>The production date of an instant.</summary>
    procedure ProductionDate(At: DateTime): Date
    begin
        exit(DatePart(LocalDateTime(At) - DayStartOffset()));
    end;

    /// <summary>The production date of a period that ends at PeriodEnd. A period ending exactly at a day start
    /// belongs to the day before.</summary>
    procedure PeriodProductionDate(PeriodEnd: DateTime): Date
    begin
        exit(ProductionDate(PeriodEnd - 1));
    end;

    /// <summary>The dates the integration user may post on: its User Setup when that sets them, else the
    /// General Ledger Setup. A blank bound is open.</summary>
    procedure AllowedPostingRange(var AllowFrom: Date; var AllowTo: Date)
    var
        UserSetup: Record "User Setup";
        GeneralLedgerSetup: Record "General Ledger Setup";
    begin
        if UserSetup.Get(UserId()) then
            if (UserSetup."Allow Posting From" <> 0D) or (UserSetup."Allow Posting To" <> 0D) then begin
                AllowFrom := UserSetup."Allow Posting From";
                AllowTo := UserSetup."Allow Posting To";
                exit;
            end;
        if GeneralLedgerSetup.Get() then begin
            AllowFrom := GeneralLedgerSetup."Allow Posting From";
            AllowTo := GeneralLedgerSetup."Allow Posting To";
        end;
    end;

    local procedure DayStartOffset(): Duration
    begin
        ReadSetup();
        if Setup."Production Day Starts At" = 0T then
            exit(0);
        exit(Setup."Production Day Starts At" - 000000T);
    end;

    // Format 9 writes a DateTime as ISO 8601 in UTC, independent of the session's zone: the value carries the
    // wall-clock reading already, so its UTC text is that reading.
    local procedure DatePart(Value: DateTime): Date
    var
        Result: Date;
    begin
        Evaluate(Result, CopyStr(Format(Value, 0, 9), 1, 10), 9);
        exit(Result);
    end;

    local procedure TimePart(Value: DateTime): Time
    var
        Result: Time;
    begin
        Evaluate(Result, CopyStr(Format(Value, 0, 9), 12, 8), 9);
        exit(Result);
    end;

    local procedure ReadSetup()
    begin
        if SetupRead then
            exit;
        Setup.GetOrInit();
        SetupRead := true;
    end;
}
