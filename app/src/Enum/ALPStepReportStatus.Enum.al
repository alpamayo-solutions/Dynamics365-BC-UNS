/// <summary>A step report is Active until a later revision of the same period supersedes it.</summary>
enum 50103 "ALP Step Report Status"
{
    Extensible = false;

    value(0; Active)
    {
        Caption = 'Active';
    }
    value(1; Superseded)
    {
        Caption = 'Superseded';
    }
}
