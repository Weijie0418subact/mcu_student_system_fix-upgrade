using McuPortalHelper.Models;
using Microsoft.UI;
using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using Windows.UI;

namespace McuPortalHelper.Views;

public sealed partial class DashboardView : UserControl
{
    private static readonly (string Code, string Time)[] AllPeriods =
    [
        ("01", "08:10"),
        ("02", "09:10"),
        ("03", "10:10"),
        ("04", "11:10"),
        ("20", "12:00"),
        ("05", "12:50"),
        ("06", "13:50"),
        ("07", "14:50"),
        ("08", "15:50"),
        ("09", "16:50"),
        ("40", "17:40"),
        ("50", "18:30"),
        ("60", "19:25"),
        ("70", "20:20")
    ];

    private static readonly string[] DayLabels = ["星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"];

    private static readonly Color[] CourseAccents =
    [
        Color.FromArgb(255, 37, 99, 235),   // Indigo Blue
        Color.FromArgb(255, 13, 148, 136),  // Teal
        Color.FromArgb(255, 124, 58, 237),  // Violet
        Color.FromArgb(255, 217, 70, 95),   // Rose
        Color.FromArgb(255, 217, 119, 6),   // Amber
        Color.FromArgb(255, 22, 163, 74),   // Emerald
        Color.FromArgb(255, 2, 132, 199),   // Sky
        Color.FromArgb(255, 192, 38, 211),  // Fuchsia
        Color.FromArgb(255, 234, 88, 12),   // Orange
        Color.FromArgb(255, 79, 70, 229)    // Deep Indigo
    ];

    // Cached state so changing Light/Dark theme re-renders all dynamic elements cleanly
    private IReadOnlyList<CourseListItem>? _lastCourses;
    private IReadOnlyList<ScheduleSlot>? _lastSlots;
    private string _lastSourceLabel = string.Empty;
    private IReadOnlyList<ScoreRow>? _lastScores;
    private bool _studentLoggedIn;
    private bool _moodleLoggedIn;
    private string _studentStatusLabel = "學生系統：準備中";
    private string _moodleStatusLabel = "Moodle：準備中";

    public event Action? OpenStudentPortalRequested;
    public event Action? OpenMoodlePortalRequested;
    public event Action<string?>? OpenAttendanceRequested;
    public event Action? OpenScoresRequested;
    public event Action? OpenScheduleWebRequested;
    public event Action<string, string>? OpenUrlInStudentTabRequested;
    public event Action? SyncAllRequested;

    private bool IsDark => ActualTheme == ElementTheme.Dark;

    private SolidColorBrush PrimaryTextBrush => new(IsDark
        ? Color.FromArgb(255, 243, 244, 246)
        : Color.FromArgb(255, 17, 24, 39));

    private SolidColorBrush SecondaryTextBrush => new(IsDark
        ? Color.FromArgb(255, 156, 163, 175)
        : Color.FromArgb(255, 75, 85, 99));

    private SolidColorBrush CellBorderBrush => new(IsDark
        ? Color.FromArgb(255, 55, 58, 66)
        : Color.FromArgb(255, 229, 231, 235));

    private SolidColorBrush TableHeaderBgBrush => new(IsDark
        ? Color.FromArgb(255, 39, 42, 50)
        : Color.FromArgb(255, 243, 244, 246));

    private SolidColorBrush PillBgBrush => new(IsDark
        ? Color.FromArgb(255, 45, 49, 59)
        : Color.FromArgb(255, 238, 242, 246));

    public DashboardView()
    {
        InitializeComponent();
        LoadHeroIcon();
        ActualThemeChanged += (_, _) => ReapplyThemeVisuals();
    }

    private void DashboardScroll_SizeChanged(object sender, SizeChangedEventArgs e)
    {
        var available = Math.Max(680, e.NewSize.Width - 48);
        DashboardRootContainer.Width = Math.Min(1120, available);
    }

    private void LoadHeroIcon()
    {
        try
        {
            var iconPath = Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.png");
            if (File.Exists(iconPath))
            {
                HeroIcon.Source = new BitmapImage(new Uri(iconPath));
            }
        }
        catch { }
    }

    public void ReapplyThemeVisuals()
    {
        ApplyStatusChipVisual(true, _studentStatusLabel, _studentLoggedIn);
        ApplyStatusChipVisual(false, _moodleStatusLabel, _moodleLoggedIn);
        if (_lastCourses is not null) RenderCourseList(_lastCourses);
        if (_lastSlots is not null) RenderSchedule(_lastSlots, _lastSourceLabel);
        if (_lastScores is not null) RenderScores(_lastScores);
    }

    public void UpdatePortalStatus(bool isStudent, string text, bool isSuccess)
    {
        // Strip leading emoji/checkmarks so the clean colored status dot represents state
        var cleanText = text
            .Replace("🎓 ", "")
            .Replace("📚 ", "")
            .Replace(" ✅", "")
            .Trim();

        if (isStudent)
        {
            _studentLoggedIn = isSuccess;
            _studentStatusLabel = cleanText;
        }
        else
        {
            _moodleLoggedIn = isSuccess;
            _moodleStatusLabel = cleanText;
        }

        ApplyStatusChipVisual(isStudent, cleanText, isSuccess);
    }

    private void ApplyStatusChipVisual(bool isStudent, string text, bool isSuccess)
    {
        var chip = isStudent ? StudentStatusChip : MoodleStatusChip;
        var dot = isStudent ? StudentStatusDot : MoodleStatusDot;
        var label = isStudent ? StudentStatusText : MoodleStatusText;

        label.Text = text;
        if (isSuccess)
        {
            chip.Background = new SolidColorBrush(IsDark
                ? Color.FromArgb(42, 16, 185, 129)
                : Color.FromArgb(255, 236, 253, 245));
            chip.BorderBrush = new SolidColorBrush(IsDark
                ? Color.FromArgb(100, 52, 211, 153)
                : Color.FromArgb(255, 167, 243, 208));
            dot.Fill = new SolidColorBrush(IsDark
                ? Color.FromArgb(255, 52, 211, 153)
                : Color.FromArgb(255, 16, 185, 129));
            label.Foreground = new SolidColorBrush(IsDark
                ? Color.FromArgb(255, 167, 243, 208)
                : Color.FromArgb(255, 6, 95, 70));
        }
        else
        {
            chip.Background = PillBgBrush;
            chip.BorderBrush = CellBorderBrush;
            dot.Fill = new SolidColorBrush(Color.FromArgb(255, 148, 163, 184));
            label.Foreground = SecondaryTextBrush;
        }
    }

    public void UpdateGreeting(string greeting)
    {
        if (!string.IsNullOrWhiteSpace(greeting))
        {
            GreetingText.Text = greeting;
        }
    }

    public void SetScheduleLoading(bool loading, string? statusText = null)
    {
        ScheduleLoadingRing.IsActive = loading;
        ScheduleLoadingRing.Visibility = loading ? Visibility.Visible : Visibility.Collapsed;
        if (statusText is not null) ScheduleStatusText.Text = statusText;
    }

    public void SetScoresLoading(bool loading, string? statusText = null)
    {
        ScoresLoadingRing.IsActive = loading;
        ScoresLoadingRing.Visibility = loading ? Visibility.Visible : Visibility.Collapsed;
        if (statusText is not null) ScoresStatusText.Text = statusText;
    }

    public void RenderCourseList(IReadOnlyList<CourseListItem> courses)
    {
        _lastCourses = courses;
        CourseListStack.Children.Clear();
        if (courses.Count == 0)
        {
            CourseListEmptyText.Text = "目前查無課程資料（請確認學生系統已登入）。";
            CourseListEmptyText.Visibility = Visibility.Visible;
            CourseCountText.Text = string.Empty;
            return;
        }

        CourseListEmptyText.Visibility = Visibility.Collapsed;
        CourseCountText.Text = $"共 {courses.Count} 門課";

        var primaryBrush = PrimaryTextBrush;
        var secondaryBrush = SecondaryTextBrush;
        var pillBg = PillBgBrush;
        var pillBorder = CellBorderBrush;

        foreach (var course in courses)
        {
            var rowBtn = new Button
            {
                HorizontalAlignment = HorizontalAlignment.Stretch,
                HorizontalContentAlignment = HorizontalAlignment.Stretch,
                Padding = new Thickness(10, 7, 10, 7),
                CornerRadius = new CornerRadius(8),
                Background = new SolidColorBrush(Colors.Transparent),
                BorderThickness = new Thickness(0)
            };
            ToolTipService.SetToolTip(rowBtn, $"{course.ClassCode} {course.CourseName}\n考勤狀態：{course.StatusTooltip}\n點擊開啟教學大綱");

            var grid = new Grid { ColumnSpacing = 10 };
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var classPill = new Border
            {
                Background = pillBg,
                BorderBrush = pillBorder,
                BorderThickness = new Thickness(1),
                CornerRadius = new CornerRadius(6),
                Padding = new Thickness(7, 2, 7, 2),
                VerticalAlignment = VerticalAlignment.Center,
                Child = new TextBlock
                {
                    Text = course.ClassCode,
                    FontSize = 11.5,
                    FontWeight = FontWeights.SemiBold,
                    Foreground = secondaryBrush
                }
            };
            Grid.SetColumn(classPill, 0);

            var nameBlock = new TextBlock
            {
                Text = course.CourseName,
                FontSize = 13.5,
                FontWeight = FontWeights.Medium,
                Foreground = primaryBrush,
                TextTrimming = TextTrimming.CharacterEllipsis,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetColumn(nameBlock, 1);

            var emojiBlock = new TextBlock
            {
                Text = course.StatusEmoji,
                FontSize = 15,
                VerticalAlignment = VerticalAlignment.Center
            };
            Grid.SetColumn(emojiBlock, 2);

            grid.Children.Add(classPill);
            grid.Children.Add(nameBlock);
            grid.Children.Add(emojiBlock);
            rowBtn.Content = grid;

            if (!string.IsNullOrEmpty(course.SyllabusUrl))
            {
                var url = course.SyllabusUrl;
                var title = course.CourseName;
                rowBtn.Click += (_, _) => OpenUrlInStudentTabRequested?.Invoke(url, title);
            }

            CourseListStack.Children.Add(rowBtn);
        }
    }

    public void RenderSchedule(IReadOnlyList<ScheduleSlot> slots, string sourceLabel)
    {
        _lastSlots = slots;
        _lastSourceLabel = sourceLabel;

        TimetableGrid.Children.Clear();
        TimetableGrid.RowDefinitions.Clear();
        TimetableGrid.ColumnDefinitions.Clear();

        // Filter strictly to valid occupied slots so stray empty cells don't add empty Saturday/Sunday columns
        var validSlots = slots
            .Where(s => !string.IsNullOrWhiteSpace(s.CourseName) && s.DayIndex >= 0 && s.DayIndex <= 6)
            .ToList();

        if (validSlots.Count == 0)
        {
            ScheduleStatusText.Text = "目前無課表資料（可點右上角「開啟原頁面」檢查或稍後重試）。";
            return;
        }

        ScheduleStatusText.Text = $"已自動同步 {validSlots.Count} 節課程（來源：{sourceLabel}）";

        var maxDay = Math.Max(4, validSlots.Max(s => s.DayIndex));
        var dayCount = Math.Min(7, maxDay + 1);

        var occupiedCodes = validSlots.Select(s => s.PeriodCode).ToHashSet();
        var visiblePeriods = AllPeriods
            .Where((p, idx) => idx <= 9 || occupiedCodes.Contains(p.Code))
            .ToList();

        var courseColorMap = new Dictionary<string, Color>();
        var colorIdx = 0;
        foreach (var name in validSlots.Select(s => s.CourseName).Distinct())
        {
            courseColorMap[name] = CourseAccents[colorIdx % CourseAccents.Length];
            colorIdx++;
        }

        TimetableGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(66) });
        for (var d = 0; d < dayCount; d++)
        {
            TimetableGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        }

        var primaryBrush = PrimaryTextBrush;
        var secondaryBrush = SecondaryTextBrush;
        var borderBrush = CellBorderBrush;
        var headerBg = TableHeaderBgBrush;

        TimetableGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        AddHeaderCell("節次", 0, 0, headerBg, borderBrush, primaryBrush);
        for (var d = 0; d < dayCount; d++)
        {
            AddHeaderCell(DayLabels[d], 0, d + 1, headerBg, borderBrush, primaryBrush);
        }

        var slotMap = new Dictionary<(string, int), ScheduleSlot>();
        foreach (var s in validSlots)
        {
            slotMap[(s.PeriodCode, s.DayIndex)] = s;
        }

        for (var r = 0; r < visiblePeriods.Count; r++)
        {
            var (periodCode, timeLabel) = visiblePeriods[r];
            var gridRow = r + 1;
            TimetableGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

            var periodCell = new Border
            {
                BorderBrush = borderBrush,
                BorderThickness = new Thickness(0, 0, 1, 1),
                Padding = new Thickness(4, 8, 4, 8),
                Child = new StackPanel
                {
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    Children =
                    {
                        new TextBlock { Text = periodCode, FontSize = 12.5, FontWeight = FontWeights.SemiBold, Foreground = primaryBrush, HorizontalAlignment = HorizontalAlignment.Center },
                        new TextBlock { Text = timeLabel, FontSize = 11, Foreground = secondaryBrush, HorizontalAlignment = HorizontalAlignment.Center }
                    }
                }
            };
            Grid.SetRow(periodCell, gridRow);
            Grid.SetColumn(periodCell, 0);
            TimetableGrid.Children.Add(periodCell);

            for (var d = 0; d < dayCount; d++)
            {
                var cellHost = new Border
                {
                    BorderBrush = borderBrush,
                    BorderThickness = new Thickness(0, 0, d == dayCount - 1 ? 0 : 1, 1),
                    Padding = new Thickness(3),
                    MinHeight = 54
                };

                if (slotMap.TryGetValue((periodCode, d), out var slot))
                {
                    var accent = courseColorMap[slot.CourseName];
                    byte fillAlpha = IsDark ? (byte)50 : (byte)28;
                    byte borderAlpha = IsDark ? (byte)110 : (byte)75;

                    var card = new Border
                    {
                        Background = new SolidColorBrush(Color.FromArgb(fillAlpha, accent.R, accent.G, accent.B)),
                        BorderBrush = new SolidColorBrush(Color.FromArgb(borderAlpha, accent.R, accent.G, accent.B)),
                        BorderThickness = new Thickness(1),
                        CornerRadius = new CornerRadius(8),
                        Padding = new Thickness(0)
                    };

                    var innerGrid = new Grid();
                    innerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(4) });
                    innerGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

                    var accentBar = new Border
                    {
                        Background = new SolidColorBrush(accent),
                        CornerRadius = new CornerRadius(8, 0, 0, 8)
                    };
                    Grid.SetColumn(accentBar, 0);

                    var textStack = new StackPanel
                    {
                        Padding = new Thickness(7, 5, 6, 5),
                        Spacing = 2,
                        VerticalAlignment = VerticalAlignment.Center
                    };
                    textStack.Children.Add(new TextBlock
                    {
                        Text = slot.CourseName,
                        FontSize = 12.5,
                        FontWeight = FontWeights.SemiBold,
                        Foreground = primaryBrush,
                        TextWrapping = TextWrapping.Wrap,
                        MaxLines = 2
                    });

                    if (!string.IsNullOrWhiteSpace(slot.Room))
                    {
                        textStack.Children.Add(new TextBlock
                        {
                            Text = $"📍 {slot.Room}",
                            FontSize = 11,
                            FontWeight = FontWeights.Medium,
                            Foreground = secondaryBrush,
                            TextTrimming = TextTrimming.CharacterEllipsis
                        });
                    }
                    Grid.SetColumn(textStack, 1);

                    innerGrid.Children.Add(accentBar);
                    innerGrid.Children.Add(textStack);
                    card.Child = innerGrid;
                    ToolTipService.SetToolTip(card, $"{slot.CourseCode} {slot.CourseName}\n教室：{slot.Room}\n節次：{periodCode}（{timeLabel}）");

                    cellHost.Child = card;
                }

                Grid.SetRow(cellHost, gridRow);
                Grid.SetColumn(cellHost, d + 1);
                TimetableGrid.Children.Add(cellHost);
            }
        }
    }

    private void AddHeaderCell(string text, int row, int col, Brush bg, Brush border, Brush fg)
    {
        var cell = new Border
        {
            Background = bg,
            BorderBrush = border,
            BorderThickness = new Thickness(0, 0, 0, 1),
            Padding = new Thickness(6, 8, 6, 8),
            CornerRadius = col == 0 ? new CornerRadius(8, 0, 0, 0) : new CornerRadius(0),
            Child = new TextBlock
            {
                Text = text,
                FontSize = 12.5,
                FontWeight = FontWeights.SemiBold,
                Foreground = fg,
                HorizontalAlignment = HorizontalAlignment.Center
            }
        };
        Grid.SetRow(cell, row);
        Grid.SetColumn(cell, col);
        TimetableGrid.Children.Add(cell);
    }

    public void RenderScores(IReadOnlyList<ScoreRow> rows)
    {
        _lastScores = rows;
        ScoresTableContainer.Children.Clear();
        ScoresTableContainer.RowDefinitions.Clear();
        ScoresTableContainer.ColumnDefinitions.Clear();

        if (rows.Count == 0)
        {
            ScoresStatusText.Text = "本學期目前尚無已公告成績（可點右側「完整成績查詢」檢視歷年成績）。";
            return;
        }

        ScoresStatusText.Text = $"已同步 {rows.Count} 筆成績資料";

        string[] headers = ["科目名稱", "選別", "學分", "平時", "期中", "期末", "學期", "等級"];
        double[] widths = [2.4, 0.7, 0.55, 0.65, 0.65, 0.65, 0.7, 0.6];

        for (var i = 0; i < headers.Length; i++)
        {
            ScoresTableContainer.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(widths[i], GridUnitType.Star) });
        }

        ScoresTableContainer.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        var borderBrush = CellBorderBrush;
        var headerBg = TableHeaderBgBrush;
        var primaryBrush = PrimaryTextBrush;

        for (var c = 0; c < headers.Length; c++)
        {
            var hdr = new Border
            {
                Background = headerBg,
                BorderBrush = borderBrush,
                BorderThickness = new Thickness(0, 0, 0, 1),
                Padding = new Thickness(8, 7, 8, 7),
                Child = new TextBlock
                {
                    Text = headers[c],
                    FontSize = 12,
                    FontWeight = FontWeights.SemiBold,
                    Foreground = primaryBrush,
                    HorizontalAlignment = c == 0 ? HorizontalAlignment.Left : HorizontalAlignment.Center
                }
            };
            Grid.SetRow(hdr, 0);
            Grid.SetColumn(hdr, c);
            ScoresTableContainer.Children.Add(hdr);
        }

        for (var r = 0; r < rows.Count; r++)
        {
            var row = rows[r];
            ScoresTableContainer.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            string[] values =
            [
                row.CourseName,
                row.Category,
                row.Credits,
                string.IsNullOrEmpty(row.Regular) ? "-" : row.Regular,
                string.IsNullOrEmpty(row.Midterm) ? "-" : row.Midterm,
                string.IsNullOrEmpty(row.Final) ? "-" : row.Final,
                string.IsNullOrEmpty(row.Semester) ? "-" : row.Semester,
                string.IsNullOrEmpty(row.Grade) ? "-" : row.Grade
            ];

            for (var c = 0; c < values.Length; c++)
            {
                var cell = new Border
                {
                    BorderBrush = borderBrush,
                    BorderThickness = new Thickness(0, 0, 0, 1),
                    Padding = new Thickness(8, 7, 8, 7),
                    Child = new TextBlock
                    {
                        Text = values[c],
                        FontSize = 12.5,
                        FontWeight = c is 0 or 6 ? FontWeights.SemiBold : FontWeights.Normal,
                        Foreground = primaryBrush,
                        TextTrimming = TextTrimming.CharacterEllipsis,
                        HorizontalAlignment = c == 0 ? HorizontalAlignment.Left : HorizontalAlignment.Center
                    }
                };
                Grid.SetRow(cell, r + 1);
                Grid.SetColumn(cell, c);
                ScoresTableContainer.Children.Add(cell);
            }
        }
    }

    // === Event Forwarding ===
    private void OpenStudentPortal_Click(object sender, RoutedEventArgs e) => OpenStudentPortalRequested?.Invoke();
    private void OpenMoodlePortal_Click(object sender, RoutedEventArgs e) => OpenMoodlePortalRequested?.Invoke();
    private void OpenAttendance_Click(object sender, RoutedEventArgs e) => OpenAttendanceRequested?.Invoke(null);
    private void OpenScores_Click(object sender, RoutedEventArgs e) => OpenScoresRequested?.Invoke();
    private void OpenScheduleWeb_Click(object sender, RoutedEventArgs e) => OpenScheduleWebRequested?.Invoke();
    private void SyncAllButton_Click(object sender, RoutedEventArgs e) => SyncAllRequested?.Invoke();

    private void AttendanceQuickAction_Click(object sender, RoutedEventArgs e)
    {
        var page = (sender as FrameworkElement)?.Tag as string;
        OpenAttendanceRequested?.Invoke(page);
    }
}
