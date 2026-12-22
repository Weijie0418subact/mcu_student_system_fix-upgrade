namespace McuPortalHelper.Models;

public sealed class CourseListItem
{
    public string ClassCode { get; set; } = string.Empty;
    public string CourseName { get; set; } = string.Empty;
    public string SyllabusUrl { get; set; } = string.Empty;
    public int StatusLevel { get; set; } = 1; // 1 = green, 2 = yellow, 3 = red

    public string StatusEmoji => StatusLevel switch
    {
        3 => "🔴",
        2 => "🟡",
        _ => "🟢"
    };

    public string StatusTooltip => StatusLevel switch
    {
        3 => "缺課已達 1/3 以上(含)",
        2 => "缺課已達 1/4 以上(含)",
        _ => "缺課低於 1/4"
    };
}

public sealed class ScheduleSlot
{
    public string PeriodCode { get; set; } = string.Empty; // "01", "02", ..., "70"
    public int DayIndex { get; set; } // 0 = Mon .. 6 = Sun
    public string CourseCode { get; set; } = string.Empty;
    public string CourseName { get; set; } = string.Empty;
    public string Room { get; set; } = string.Empty;
}

public sealed class ScoreRow
{
    public string Category { get; set; } = string.Empty;     // 選別
    public string CourseCode { get; set; } = string.Empty;   // 科目代號
    public string CourseName { get; set; } = string.Empty;   // 科目簡稱
    public string Credits { get; set; } = string.Empty;      // 學分
    public string Regular { get; set; } = string.Empty;      // 平時
    public string Midterm { get; set; } = string.Empty;      // 期中
    public string Final { get; set; } = string.Empty;        // 期末
    public string Semester { get; set; } = string.Empty;     // 學期
    public string Grade { get; set; } = string.Empty;        // 等級
    public string OverAbsence { get; set; } = string.Empty;  // 缺課超過1/3
}

public sealed class AttendanceMenuItem
{
    public string Title { get; set; } = string.Empty;
    public string Subtitle { get; set; } = string.Empty;
    public string Icon { get; set; } = string.Empty;
    public string TargetPage { get; set; } = string.Empty;
}
