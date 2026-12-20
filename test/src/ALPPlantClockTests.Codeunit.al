codeunit 50156 "ALP Plant Clock Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit Assert;
        Helper: Codeunit "ALP Test Helper";

    [Test]
    procedure BlankTimeZone_IsUtc()
    var
        PlantClock: Codeunit "ALP Plant Clock";
    begin
        Helper.SetClock('', 0T);

        Assert.AreEqual(WorkDate(), PlantClock.LocalDate(Helper.Utc(WorkDate(), '23:30:00')), 'Date');
        Assert.AreEqual(233000T, PlantClock.LocalTime(Helper.Utc(WorkDate(), '23:30:00')), 'Time');
    end;

    [Test]
    procedure LocalDate_UsesPlantZone()
    var
        PlantClock: Codeunit "ALP Plant Clock";
    begin
        // 23:30 UTC is already the next day in Zurich (00:30 in winter, 01:30 in summer).
        Helper.SetClock('W. Europe Standard Time', 0T);

        Assert.AreEqual(CalcDate('<+1D>', WorkDate()), PlantClock.LocalDate(Helper.Utc(WorkDate(), '23:30:00')), 'Date');

        Helper.SetClock('', 0T);
    end;

    [Test]
    procedure ProductionDate_BeforeDayStart_IsDayBefore()
    var
        PlantClock: Codeunit "ALP Plant Clock";
    begin
        Helper.SetClock('W. Europe Standard Time', 060000T);

        Assert.AreEqual(CalcDate('<-1D>', WorkDate()), PlantClock.ProductionDate(Helper.Utc(WorkDate(), '03:30:00')), 'Before 06:00');
        Assert.AreEqual(WorkDate(), PlantClock.ProductionDate(Helper.Utc(WorkDate(), '07:30:00')), 'After 06:00');

        Helper.SetClock('', 0T);
    end;

    [Test]
    procedure PeriodEndingAtDayStart_BelongsToDayBefore()
    var
        PlantClock: Codeunit "ALP Plant Clock";
    begin
        Helper.SetClock('', 0T);

        Assert.AreEqual(CalcDate('<-1D>', WorkDate()), PlantClock.PeriodProductionDate(Helper.Utc(WorkDate(), '00:00:00')), 'Period ending at midnight');
    end;

    [Test]
    procedure TimeZone_IsAcceptedAsTyped()
    var
        Setup: Record "ALP Shopfloor Setup";
    begin
        // As an admin types it on the setup page: through the field's validation.
        Setup.GetOrInit();

        Setup.Validate("Time Zone", 'W. Europe Standard Time');

        Assert.AreEqual('W. Europe Standard Time', Setup."Time Zone", 'Time zone');
    end;

    [Test]
    procedure TimeZone_UnknownIsRefused()
    var
        Setup: Record "ALP Shopfloor Setup";
    begin
        Setup.GetOrInit();

        asserterror Setup.Validate("Time Zone", 'No Such Zone');
    end;
}
