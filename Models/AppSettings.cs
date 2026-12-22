namespace McuPortalHelper.Models;

public enum StudentThemeMode
{
    Light = 0,
    Dark = 1,
    Original = 2
}

public enum PortalKind
{
    Dashboard = 0,
    Student = 1,
    Moodle = 2
}

public sealed class AppSettings
{
    public string StudentUsername { get; set; } = string.Empty;
    public string StudentPasswordProtected { get; set; } = string.Empty;
    public bool StudentAutoFill { get; set; } = true;
    public bool StudentAutoLogin { get; set; } = true;

    public bool UseSameCredentialsForMoodle { get; set; } = true;
    public string MoodleUsername { get; set; } = string.Empty;
    public string MoodlePasswordProtected { get; set; } = string.Empty;
    public bool MoodleAutoFill { get; set; } = true;
    public bool MoodleAutoLogin { get; set; } = true;

    public bool AutoFixCookieErrors { get; set; } = true;
    public StudentThemeMode StudentTheme { get; set; } = StudentThemeMode.Light;
    public PortalKind DefaultPortal { get; set; } = PortalKind.Dashboard;
}
