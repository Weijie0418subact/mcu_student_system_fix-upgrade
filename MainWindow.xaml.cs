using System.Text.Json;
using McuPortalHelper.Models;
using McuPortalHelper.Services;
using McuPortalHelper.Views;
using Microsoft.UI;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media.Imaging;
using Microsoft.Web.WebView2.Core;
using Windows.Graphics;
using Windows.System;
using Windows.UI;

namespace McuPortalHelper;

public sealed partial class MainWindow : Window
{
    private sealed class PortalTabContext
    {
        public required PortalKind Portal { get; init; }
        public required bool IsPinned { get; init; }
        public required TabViewItem TabItem { get; init; }
        public WebView2? WebView { get; init; }
        public string? ThemeScriptId { get; set; }
        public string? PendingAttendanceTarget { get; set; }
    }

    private readonly SettingsService _settingsService;
    private readonly List<PortalTabContext> _tabs = new();
    private readonly SemaphoreSlim _dialogLock = new(1, 1);
    private readonly SemaphoreSlim _dashboardSyncLock = new(1, 1);

    private CoreWebView2Environment? _studentEnv;
    private CoreWebView2Environment? _moodleEnv;
    private PortalTabContext? _dashboardTab;
    private PortalTabContext? _studentMainTab;
    private PortalTabContext? _moodleMainTab;

    private bool _dashboardWorkerInitialized;
    private bool _hasInitialDashboardSynced;
    private bool _moodleRedirectedAfterLogin;

    // Cookie error recovery guard (keeps Error_Msg.asp from looping if server is down)
    private int _studentCookieRecoveryCount;
    private DateTime _studentRecoveryWindowStart = DateTime.MinValue;

    // One-shot login failure guards (prevents account lockout if password in Settings is wrong)
    private bool _studentAutoLoginSubmitted;
    private bool _studentLoginFailed;
    private bool _moodleAutoLoginSubmitted;
    private bool _moodleLoginFailed;

    public MainWindow(SettingsService settingsService)
    {
        _settingsService = settingsService;
        InitializeComponent();

        Title = "銘傳大學校園系統小幫手";
        ExtendsContentIntoTitleBar = true;
        SetTitleBar(AppTitleBarDragRegion);
        AppWindow.Resize(new SizeInt32(1420, 920));

        ApplyAppIcons();
        WireDashboardEvents();
        SyncThemeUiFromSettings();

        RootGrid.ActualThemeChanged += (_, _) => UpdateTitleBarCaptionColors();
        RootGrid.Loaded += RootGrid_Loaded;
    }

    private void ApplyAppIcons()
    {
        try
        {
            var icoPath = Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.ico");
            if (File.Exists(icoPath))
            {
                AppWindow.SetIcon(icoPath);
            }

            var pngPath = Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.png");
            if (File.Exists(pngPath))
            {
                TitleBarIcon.Source = new BitmapImage(new Uri(pngPath));
            }
        }
        catch
        {
            // Ignore icon errors.
        }
    }

    private void WireDashboardEvents()
    {
        DashboardControl.OpenStudentPortalRequested += () =>
        {
            if (_studentMainTab is not null) MainTabView.SelectedItem = _studentMainTab.TabItem;
        };
        DashboardControl.OpenMoodlePortalRequested += () =>
        {
            if (_moodleMainTab is not null) MainTabView.SelectedItem = _moodleMainTab.TabItem;
        };
        DashboardControl.OpenAttendanceRequested += async targetPage =>
        {
            await OpenAttendanceTabAsync(targetPage);
        };
        DashboardControl.OpenScoresRequested += async () =>
        {
            await OpenStudentSubTabAsync(PortalScripts.ScoreEntryUrl, "成績查詢系統", "\uE9D2");
        };
        DashboardControl.OpenScheduleWebRequested += async () =>
        {
            await OpenStudentSubTabAsync(PortalScripts.ScheduleEntryUrl, "選課課表查詢", "\uE787");
        };
        DashboardControl.OpenUrlInStudentTabRequested += async (url, title) =>
        {
            await OpenStudentSubTabAsync(url, title, "\uE8A5");
        };
        DashboardControl.SyncAllRequested += async () =>
        {
            await TriggerFullDashboardSyncAsync(forceReloadDefault: true);
        };
    }

    private async void RootGrid_Loaded(object sender, RoutedEventArgs e)
    {
        RootGrid.Loaded -= RootGrid_Loaded;
        await InitializePortalsAsync();
    }

    private async Task InitializePortalsAsync()
    {
        try
        {
            LoadingOverlay.IsActive = true;
            LoadingOverlay.Visibility = Visibility.Visible;

            // 1. Add Pinned Dashboard Tab first
            var dashTabItem = new TabViewItem
            {
                Header = "首頁概覽",
                IsClosable = false,
                IconSource = new FontIconSource { Glyph = "\uE80F" }
            };
            _dashboardTab = new PortalTabContext
            {
                Portal = PortalKind.Dashboard,
                IsPinned = true,
                TabItem = dashTabItem,
                WebView = null
            };
            dashTabItem.Tag = _dashboardTab;
            _tabs.Add(_dashboardTab);
            MainTabView.TabItems.Add(dashTabItem);

            // 2. Create two completely isolated WebView2 environments (Student vs Moodle)
            _studentEnv = await CoreWebView2Environment.CreateWithOptionsAsync(
                string.Empty,
                _settingsService.StudentProfileFolder,
                null);

            _moodleEnv = await CoreWebView2Environment.CreateWithOptionsAsync(
                string.Empty,
                _settingsService.MoodleProfileFolder,
                null);

            // 3. Create Pinned Student & Moodle Tabs — BOTH navigate & auto-login immediately on startup!
            DashboardControl.UpdatePortalStatus(isStudent: true, "🎓 學生系統：連線中…", false);
            DashboardControl.UpdatePortalStatus(isStudent: false, "📚 Moodle：連線中…", false);

            _studentMainTab = await CreateWebPortalTabAsync(
                PortalKind.Student,
                isPinned: true,
                title: "學生資訊系統",
                iconGlyph: "\uE7BE",
                initialUrl: PortalScripts.StudentSystemUrl);

            _moodleMainTab = await CreateWebPortalTabAsync(
                PortalKind.Moodle,
                isPinned: true,
                title: "Moodle 課程",
                iconGlyph: "\uE82D",
                initialUrl: PortalScripts.MoodleHomeUrl);

            // 4. Select default startup tab (Dashboard by default!)
            MainTabView.SelectedItem = _settingsService.Current.DefaultPortal switch
            {
                PortalKind.Student => _studentMainTab.TabItem,
                PortalKind.Moodle => _moodleMainTab.TabItem,
                _ => _dashboardTab.TabItem
            };

            UpdateActiveTabUi();

            var (stuUser, stuPass) = await _settingsService.GetStudentCredentialsAsync();
            var (mooUser, mooPass) = await _settingsService.GetMoodleCredentialsAsync();
            if (string.IsNullOrEmpty(stuUser) && string.IsNullOrEmpty(stuPass) &&
                string.IsNullOrEmpty(mooUser) && string.IsNullOrEmpty(mooPass))
            {
                DashboardControl.UpdatePortalStatus(true, "🎓 學生系統：未設定帳密", false);
                DashboardControl.UpdatePortalStatus(false, "📚 Moodle：未設定帳密", false);
                ShowInfoBar(
                    "請先設定帳號密碼以啟用自動登入",
                    "點上方「設定」輸入學號與密碼（透過 Windows DPAPI 本機加密儲存），儲存後將自動登入學生系統與 Moodle 並同步首頁課表與成績。",
                    InfoBarSeverity.Informational);
            }
        }
        catch (Exception ex)
        {
            ShowInfoBar("初始化 WebView2 失敗", ex.Message, InfoBarSeverity.Error);
        }
        finally
        {
            LoadingOverlay.IsActive = false;
            LoadingOverlay.Visibility = Visibility.Collapsed;
        }
    }

    private async Task<PortalTabContext> CreateWebPortalTabAsync(
        PortalKind portal,
        bool isPinned,
        string title,
        string iconGlyph,
        string? initialUrl,
        bool attachToNewWindow = false,
        string? pendingAttendanceTarget = null)
    {
        var webView = new WebView2
        {
            Visibility = Visibility.Collapsed,
            HorizontalAlignment = HorizontalAlignment.Stretch,
            VerticalAlignment = VerticalAlignment.Stretch
        };
        ContentHostGrid.Children.Add(webView);

        var tabItem = new TabViewItem
        {
            Header = title,
            IsClosable = !isPinned,
            IconSource = new FontIconSource { Glyph = iconGlyph }
        };

        var ctx = new PortalTabContext
        {
            Portal = portal,
            IsPinned = isPinned,
            TabItem = tabItem,
            WebView = webView,
            PendingAttendanceTarget = pendingAttendanceTarget
        };
        tabItem.Tag = ctx;
        _tabs.Add(ctx);
        MainTabView.TabItems.Add(tabItem);

        var env = portal == PortalKind.Student ? _studentEnv! : _moodleEnv!;
        await webView.EnsureCoreWebView2Async(env);
        ConfigureCoreWebView2(ctx);

        await RegisterThemeScriptAsync(ctx, _settingsService.Current.StudentTheme);

        if (!attachToNewWindow && !string.IsNullOrEmpty(initialUrl))
        {
            webView.CoreWebView2.Navigate(initialUrl);
        }

        return ctx;
    }

    private async Task OpenStudentSubTabAsync(string url, string title, string glyph, string? pendingAttendanceTarget = null)
    {
        if (_studentEnv is null) return;
        var tab = await CreateWebPortalTabAsync(
            PortalKind.Student,
            isPinned: false,
            title: title,
            iconGlyph: glyph,
            initialUrl: url,
            pendingAttendanceTarget: pendingAttendanceTarget);
        MainTabView.SelectedItem = tab.TabItem;
        UpdateActiveTabUi();
    }

    private async Task OpenAttendanceTabAsync(string? targetSubPage)
    {
        var sub = string.IsNullOrWhiteSpace(targetSubPage) ? "abs_w1.asp" : targetSubPage;
        await OpenStudentSubTabAsync(
            PortalScripts.AttendanceEntryUrl,
            "點名考勤系統",
            "\uE762",
            pendingAttendanceTarget: sub);
    }

    private void ConfigureCoreWebView2(PortalTabContext ctx)
    {
        var core = ctx.WebView!.CoreWebView2;
        core.Settings.AreDevToolsEnabled = true;
        core.Settings.IsStatusBarEnabled = false;
        core.Settings.AreDefaultScriptDialogsEnabled = false;

        core.NavigationStarting += (_, args) => OnNavigationStarting(ctx, args);
        core.NavigationCompleted += async (_, args) => await OnNavigationCompletedAsync(ctx, args);
        core.FrameNavigationCompleted += async (_, _) => await OnFrameNavigationCompletedAsync(ctx);
        core.SourceChanged += (_, _) =>
        {
            if (GetSelectedTabContext() == ctx) UpdateActiveTabUi();
        };
        core.HistoryChanged += (_, _) =>
        {
            if (GetSelectedTabContext() == ctx) UpdateNavButtons(ctx);
        };
        core.DocumentTitleChanged += (_, _) =>
        {
            if (!ctx.IsPinned)
            {
                var docTitle = core.DocumentTitle?.Trim();
                if (!string.IsNullOrEmpty(docTitle))
                {
                    ctx.TabItem.Header = docTitle.Length > 18 ? docTitle[..18] + "…" : docTitle;
                }
            }
        };
        core.ScriptDialogOpening += async (_, args) => await OnScriptDialogOpeningAsync(ctx, args);
        core.NewWindowRequested += async (_, args) => await OnNewWindowRequestedAsync(ctx, args);
    }

    private void OnNavigationStarting(PortalTabContext ctx, CoreWebView2NavigationStartingEventArgs args)
    {
        if (ctx.Portal != PortalKind.Student || !_settingsService.Current.AutoFixCookieErrors)
        {
            return;
        }

        var uri = args.Uri ?? string.Empty;
        if (uri.Contains("Error_Msg.asp", StringComparison.OrdinalIgnoreCase))
        {
            if (TryConsumeRecoveryBudget())
            {
                args.Cancel = true;
                _ = RecoverStudentSessionAsync("偵測到伺服器錯誤（Error_Msg.asp），已自動清除學生系統 Cookie 並重新登入。");
            }
            else
            {
                ShowInfoBar(
                    "學生系統持續回報伺服器錯誤",
                    "短時間內已自動清除 Cookie 重試兩次仍失敗，請稍後再按「清 Cookie 重登」。",
                    InfoBarSeverity.Warning);
            }
        }
    }

    private async Task OnNavigationCompletedAsync(PortalTabContext ctx, CoreWebView2NavigationCompletedEventArgs args)
    {
        if (GetSelectedTabContext() == ctx)
        {
            UpdateActiveTabUi();
        }

        if (!args.IsSuccess || ctx.WebView?.CoreWebView2 is null)
        {
            return;
        }

        var url = ctx.WebView.CoreWebView2.Source ?? string.Empty;

        // Document-created scripts may run before the page DOM exists; reapply after navigation completes.
        await ApplyThemeNowAsync(ctx, _settingsService.Current.StudentTheme);

        // If this tab was launched to initialize att_abs/index.asp?data=1, jump directly to requested attendance subpage
        if (!string.IsNullOrEmpty(ctx.PendingAttendanceTarget) &&
            url.Contains("/att_abs/index.asp", StringComparison.OrdinalIgnoreCase))
        {
            var next = ctx.PendingAttendanceTarget;
            ctx.PendingAttendanceTarget = null;
            ctx.WebView.CoreWebView2.Navigate(PortalScripts.AttendanceBaseUrl + next);
            return;
        }

        // Auto-login & Dashboard data sync
        if (ctx.Portal == PortalKind.Student)
        {
            await TryAutoFillAndLoginStudentAsync(ctx, forceManual: false);
        }
        else if (ctx.Portal == PortalKind.Moodle)
        {
            await TryAutoFillAndLoginMoodleAsync(ctx, forceManual: false);
        }
    }

    private async Task OnFrameNavigationCompletedAsync(PortalTabContext ctx)
    {
        if (_settingsService.Current.StudentTheme != StudentThemeMode.Original)
        {
            await ApplyThemeNowAsync(ctx, _settingsService.Current.StudentTheme);
        }
    }

    private async Task OnNewWindowRequestedAsync(PortalTabContext sourceCtx, CoreWebView2NewWindowRequestedEventArgs args)
    {
        var deferral = args.GetDeferral();
        try
        {
            var subTitle = sourceCtx.Portal == PortalKind.Student ? "學生系統頁面" : "Moodle 頁面";
            var glyph = sourceCtx.Portal == PortalKind.Student ? "\uE8A5" : "\uE82D";

            var newTab = await CreateWebPortalTabAsync(
                sourceCtx.Portal,
                isPinned: false,
                title: subTitle,
                iconGlyph: glyph,
                initialUrl: null,
                attachToNewWindow: true);

            args.NewWindow = newTab.WebView!.CoreWebView2;
            args.Handled = true;
            MainTabView.SelectedItem = newTab.TabItem;
            UpdateActiveTabUi();
        }
        catch (Exception ex)
        {
            ShowInfoBar("開啟新分頁失敗", ex.Message, InfoBarSeverity.Warning);
        }
        finally
        {
            deferral.Complete();
        }
    }

    private async Task OnScriptDialogOpeningAsync(PortalTabContext ctx, CoreWebView2ScriptDialogOpeningEventArgs args)
    {
        var deferral = args.GetDeferral();
        try
        {
            var message = args.Message ?? string.Empty;

            if (ctx.Portal == PortalKind.Student &&
                args.Kind == CoreWebView2ScriptDialogKind.Alert &&
                IsCookieOrSessionErrorMessage(message))
            {
                if (_settingsService.Current.AutoFixCookieErrors && !_studentLoginFailed && TryConsumeRecoveryBudget())
                {
                    args.Accept();
                    _ = RecoverStudentSessionAsync("已自動攔截 Cookie / Session 錯誤彈窗，清除學生系統獨立 Cookie 並重登。");
                    return;
                }
            }

            if (IsWrongCredentialMessage(message))
            {
                if (ctx.Portal == PortalKind.Student)
                {
                    _studentLoginFailed = true;
                    _studentAutoLoginSubmitted = false;
                    DashboardControl.UpdatePortalStatus(true, "學生系統：帳密錯誤", false);
                    ShowInfoBar(
                        "學生系統登入失敗",
                        "偵測到帳密錯誤或驗證失敗，已停止自動登入以避免帳號被鎖定。請至「設定」修正帳密後再重試。",
                        InfoBarSeverity.Error);
                }
                else
                {
                    _moodleLoginFailed = true;
                    _moodleAutoLoginSubmitted = false;
                    DashboardControl.UpdatePortalStatus(false, "Moodle：帳密錯誤", false);
                    ShowInfoBar(
                        "Moodle 登入失敗",
                        "偵測到帳密錯誤或驗證失敗，已停止自動登入以避免帳號被鎖定。請至「設定」修正帳密後再重試。",
                        InfoBarSeverity.Error);
                }
            }

            await _dialogLock.WaitAsync();
            try
            {
                var dialog = new ContentDialog
                {
                    XamlRoot = RootGrid.XamlRoot,
                    Title = ctx.Portal == PortalKind.Student ? "銘傳學生系統訊息" : "Moodle 訊息",
                    DefaultButton = ContentDialogButton.Primary
                };

                TextBox? promptBox = null;
                if (args.Kind == CoreWebView2ScriptDialogKind.Prompt)
                {
                    var panel = new StackPanel { Spacing = 10 };
                    panel.Children.Add(new TextBlock { Text = message, TextWrapping = TextWrapping.Wrap });
                    promptBox = new TextBox { Text = args.DefaultText ?? string.Empty };
                    panel.Children.Add(promptBox);
                    dialog.Content = panel;
                    dialog.PrimaryButtonText = "確定";
                    dialog.CloseButtonText = "取消";
                }
                else if (args.Kind is CoreWebView2ScriptDialogKind.Confirm or CoreWebView2ScriptDialogKind.Beforeunload)
                {
                    dialog.Content = new TextBlock { Text = message, TextWrapping = TextWrapping.Wrap };
                    dialog.PrimaryButtonText = "確定";
                    dialog.CloseButtonText = "取消";
                }
                else
                {
                    dialog.Content = new TextBlock { Text = message, TextWrapping = TextWrapping.Wrap };
                    dialog.PrimaryButtonText = "確定";
                }

                var result = await dialog.ShowAsync();
                if (result == ContentDialogResult.Primary)
                {
                    if (promptBox is not null) args.ResultText = promptBox.Text;
                    args.Accept();
                }
            }
            finally
            {
                _dialogLock.Release();
            }
        }
        finally
        {
            deferral.Complete();
        }
    }

    private static bool IsCookieOrSessionErrorMessage(string msg) =>
        msg.Contains("處理 URL 伺服器發生錯誤", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("資料遺失", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("遺失", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("Session", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("逾時", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("請重新登入", StringComparison.OrdinalIgnoreCase);

    private static bool IsWrongCredentialMessage(string msg) =>
        msg.Contains("密碼錯誤", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("帳號錯誤", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("密碼有誤", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("帳號有誤", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("帳號或密碼", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("查無此", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("登入失敗", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("驗證失敗", StringComparison.OrdinalIgnoreCase) ||
        msg.Contains("鎖定", StringComparison.OrdinalIgnoreCase);

    private bool TryConsumeRecoveryBudget()
    {
        var now = DateTime.UtcNow;
        if ((now - _studentRecoveryWindowStart).TotalSeconds > 30)
        {
            _studentRecoveryWindowStart = now;
            _studentCookieRecoveryCount = 0;
        }
        if (_studentCookieRecoveryCount >= 2) return false;
        _studentCookieRecoveryCount++;
        return true;
    }

    private async Task RecoverStudentSessionAsync(string reason)
    {
        if (_studentMainTab?.WebView?.CoreWebView2 is null) return;
        try
        {
            _studentMainTab.WebView.CoreWebView2.CookieManager.DeleteAllCookies();
            _hasInitialDashboardSynced = false;
            if (!_studentLoginFailed)
            {
                _studentAutoLoginSubmitted = false;
            }
            ShowInfoBar("已自動修復學生系統連線", reason, InfoBarSeverity.Success);
            await Task.Delay(150);
            _studentMainTab.WebView.CoreWebView2.Navigate(PortalScripts.StudentSystemUrl);
        }
        catch (Exception ex)
        {
            ShowInfoBar("自動修復失敗", ex.Message, InfoBarSeverity.Error);
        }
    }

    private async Task TryAutoFillAndLoginStudentAsync(PortalTabContext ctx, bool forceManual)
    {
        if (ctx.WebView?.CoreWebView2 is null) return;
        var url = ctx.WebView.CoreWebView2.Source ?? string.Empty;
        if (!url.Contains("www.mcu.edu.tw/student/new-query/default.asp", StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        var (username, password) = await _settingsService.GetStudentCredentialsAsync();
        var s = _settingsService.Current;

        var hasCreds = !string.IsNullOrEmpty(username) && !string.IsNullOrEmpty(password);
        if (!hasCreds && forceManual)
        {
            ShowInfoBar("尚未設定學生系統帳密", "請先點上方「設定」輸入學號與密碼。", InfoBarSeverity.Warning);
        }

        if (forceManual)
        {
            _studentLoginFailed = false;
            _studentAutoLoginSubmitted = false;
        }

        // First probe login state safely without submitting if we already failed or already submitted once
        var allowAutoSubmit = hasCreds && (forceManual || (s.StudentAutoLogin && !_studentLoginFailed && !_studentAutoLoginSubmitted));
        var allowAutoFill = hasCreds && (forceManual || (s.StudentAutoFill && !_studentLoginFailed));

        var script = PortalScripts.BuildStudentAutoLoginScript(username, password, allowAutoFill, allowAutoSubmit);
        var raw = await ctx.WebView.CoreWebView2.ExecuteScriptAsync(script);
        var status = ParseJsonProperty(raw, "status");

        if (status == "logged_in")
        {
            _studentCookieRecoveryCount = 0;
            _studentAutoLoginSubmitted = false;
            _studentLoginFailed = false;
            DashboardControl.UpdatePortalStatus(true, "學生系統：已登入", true);

            await ExtractCourseListFromDefaultAsync(ctx);

            if (!_hasInitialDashboardSynced)
            {
                _hasInitialDashboardSynced = true;
                _ = SyncScheduleAndScoresInBackgroundAsync();
            }
        }
        else if (status == "submitted")
        {
            _studentAutoLoginSubmitted = true;
            DashboardControl.UpdatePortalStatus(true, "學生系統：自動登入中…", false);
        }
        else if (status == "missing_credentials")
        {
            DashboardControl.UpdatePortalStatus(true, "學生系統：未設定帳密", false);
        }
        else if (_studentAutoLoginSubmitted && !forceManual && hasCreds)
        {
            // Returned to login page after submitting once -> stop auto-login immediately to prevent lockout!
            _studentLoginFailed = true;
            _studentAutoLoginSubmitted = false;
            DashboardControl.UpdatePortalStatus(true, "學生系統：登入失敗", false);
            ShowInfoBar(
                "學生系統登入失敗",
                "已停止自動重試以避免帳號被鎖定。請至「設定」確認學號與密碼是否正確。",
                InfoBarSeverity.Error);
        }
    }

    private async Task TryAutoFillAndLoginMoodleAsync(PortalTabContext ctx, bool forceManual)
    {
        if (ctx.WebView?.CoreWebView2 is null) return;
        var url = ctx.WebView.CoreWebView2.Source ?? string.Empty;
        if (!url.StartsWith("https://moodle.mcu.edu.tw", StringComparison.OrdinalIgnoreCase))
        {
            return;
        }

        var (username, password) = await _settingsService.GetMoodleCredentialsAsync();
        var s = _settingsService.Current;
        var hasCreds = !string.IsNullOrEmpty(username) && !string.IsNullOrEmpty(password);

        if (!hasCreds && forceManual)
        {
            ShowInfoBar("尚未設定 Moodle 帳密", "請先點上方「設定」輸入 Moodle 帳密。", InfoBarSeverity.Warning);
        }

        if (forceManual)
        {
            _moodleLoginFailed = false;
            _moodleAutoLoginSubmitted = false;
        }

        var allowAutoSubmit = hasCreds && (forceManual || (s.MoodleAutoLogin && !_moodleLoginFailed && !_moodleAutoLoginSubmitted));
        var allowAutoFill = hasCreds && (forceManual || (s.MoodleAutoFill && !_moodleLoginFailed));

        var script = PortalScripts.BuildMoodleAutoLoginScript(username, password, allowAutoFill, allowAutoSubmit);
        var raw = await ctx.WebView.CoreWebView2.ExecuteScriptAsync(script);
        var status = ParseJsonProperty(raw, "status");

        if (status == "logged_in")
        {
            _moodleAutoLoginSubmitted = false;
            _moodleLoginFailed = false;
            DashboardControl.UpdatePortalStatus(false, "Moodle：已登入", true);

            var isRootHomepage = url.Equals(PortalScripts.MoodleBaseUrl, StringComparison.OrdinalIgnoreCase)
                || url.Equals("https://moodle.mcu.edu.tw", StringComparison.OrdinalIgnoreCase)
                || url.Contains("/my/", StringComparison.OrdinalIgnoreCase);

            if (!_moodleRedirectedAfterLogin && isRootHomepage)
            {
                _moodleRedirectedAfterLogin = true;
                ctx.WebView.CoreWebView2.Navigate(PortalScripts.MoodleHomeUrl);
            }
        }
        else if (status == "submitted")
        {
            _moodleAutoLoginSubmitted = true;
            DashboardControl.UpdatePortalStatus(false, "Moodle：自動登入中…", false);
        }
        else if (status == "login_error")
        {
            _moodleLoginFailed = true;
            _moodleAutoLoginSubmitted = false;
            DashboardControl.UpdatePortalStatus(false, "Moodle：帳密錯誤", false);
            var msg = ParseJsonProperty(raw, "message") ?? "帳號或密碼錯誤";
            ShowInfoBar(
                "Moodle 登入失敗",
                $"{msg}（已停止自動重試以避免帳號被鎖定，請至「設定」確認帳密）。",
                InfoBarSeverity.Error);
        }
        else if (status == "missing_credentials")
        {
            DashboardControl.UpdatePortalStatus(false, "Moodle：未設定帳密", false);
        }
        else if (_moodleAutoLoginSubmitted && !forceManual && hasCreds)
        {
            _moodleLoginFailed = true;
            _moodleAutoLoginSubmitted = false;
            DashboardControl.UpdatePortalStatus(false, "Moodle：登入失敗", false);
            ShowInfoBar(
                "Moodle 登入失敗",
                "已停止自動重試以避免帳號被鎖定。請至「設定」確認 Moodle 帳密是否正確。",
                InfoBarSeverity.Error);
        }
    }

    // === Live Dashboard Data Extractors ===

    private async Task ExtractCourseListFromDefaultAsync(PortalTabContext studentCtx)
    {
        if (studentCtx.WebView?.CoreWebView2 is null) return;
        try
        {
            var raw = await studentCtx.WebView.CoreWebView2.ExecuteScriptAsync(PortalScripts.BuildExtractDefaultPortalDataScript());
            if (string.IsNullOrWhiteSpace(raw) || raw == "null") return;

            using var doc = JsonDocument.Parse(raw);
            var root = doc.RootElement;
            if (!root.TryGetProperty("loggedIn", out var li) || !li.GetBoolean()) return;

            if (root.TryGetProperty("greeting", out var g) && g.ValueKind == JsonValueKind.String)
            {
                var greeting = g.GetString() ?? string.Empty;
                if (!string.IsNullOrWhiteSpace(greeting))
                {
                    DashboardControl.UpdateGreeting(greeting);
                }
            }

            var courses = new List<CourseListItem>();
            if (root.TryGetProperty("courses", out var arr) && arr.ValueKind == JsonValueKind.Array)
            {
                foreach (var item in arr.EnumerateArray())
                {
                    courses.Add(new CourseListItem
                    {
                        ClassCode = item.TryGetProperty("classCode", out var cc) ? cc.GetString() ?? "" : "",
                        CourseName = item.TryGetProperty("courseName", out var cn) ? cn.GetString() ?? "" : "",
                        SyllabusUrl = item.TryGetProperty("syllabusUrl", out var su) ? su.GetString() ?? "" : "",
                        StatusLevel = item.TryGetProperty("statusLevel", out var sl) ? sl.GetInt32() : 1
                    });
                }
            }

            DashboardControl.RenderCourseList(courses);
        }
        catch
        {
            // Ignore transient extraction issues.
        }
    }

    private async Task TriggerFullDashboardSyncAsync(bool forceReloadDefault)
    {
        if (_studentMainTab?.WebView?.CoreWebView2 is not null)
        {
            if (forceReloadDefault)
            {
                await ExtractCourseListFromDefaultAsync(_studentMainTab);
            }
        }
        await SyncScheduleAndScoresInBackgroundAsync();
    }

    private async Task SyncScheduleAndScoresInBackgroundAsync()
    {
        if (_studentEnv is null) return;
        if (!await _dashboardSyncLock.WaitAsync(0)) return;

        try
        {
            if (!_dashboardWorkerInitialized)
            {
                await DashboardWorkerWebView.EnsureCoreWebView2Async(_studentEnv);
                DashboardWorkerWebView.CoreWebView2.Settings.AreDefaultScriptDialogsEnabled = false;
                DashboardWorkerWebView.CoreWebView2.ScriptDialogOpening += (_, a) => a.Accept();
                _dashboardWorkerInitialized = true;
            }

            // 1. Sync Weekly Timetable (sel2_CourseSchedule.aspx -> 方塊課表, fallback sel-5-2.asp)
            DashboardControl.SetScheduleLoading(true, "正在自動偵測並解析課表…");
            var (slots, sourceLabel) = await FetchScheduleSlotsAsync();
            DashboardControl.RenderSchedule(slots, sourceLabel);
            DashboardControl.SetScheduleLoading(false);

            // 2. Sync Semester Grades (mcu221.aspx)
            DashboardControl.SetScoresLoading(true, "正在自動同步本學期成績…");
            var scores = await FetchScoreRowsAsync();
            DashboardControl.RenderScores(scores);
            DashboardControl.SetScoresLoading(false);
        }
        catch (Exception ex)
        {
            DashboardControl.SetScheduleLoading(false, $"課表同步發生異常：{ex.Message}");
            DashboardControl.SetScoresLoading(false, "成績同步失敗，可點右側手動開啟。");
        }
        finally
        {
            _dashboardSyncLock.Release();
        }
    }

    private async Task<bool> NavigateWorkerAndWaitAsync(string url, int timeoutMs = 12000)
    {
        var core = DashboardWorkerWebView.CoreWebView2;
        var tcs = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);

        void Handler(CoreWebView2 sender, CoreWebView2NavigationCompletedEventArgs args)
        {
            // Skip intermediate Default_AspNet.asp redirect hops if still on Default_AspNet.asp
            var current = sender.Source ?? string.Empty;
            if (current.Contains("Default_AspNet.asp", StringComparison.OrdinalIgnoreCase))
            {
                return;
            }
            sender.NavigationCompleted -= Handler;
            tcs.TrySetResult(args.IsSuccess);
        }

        core.NavigationCompleted += Handler;
        core.Navigate(url);

        var completed = await Task.WhenAny(tcs.Task, Task.Delay(timeoutMs));
        core.NavigationCompleted -= Handler;
        return completed == tcs.Task && tcs.Task.Result;
    }

    private async Task<(List<ScheduleSlot> Slots, string SourceLabel)> FetchScheduleSlotsAsync()
    {
        var slots = new List<ScheduleSlot>();
        var core = DashboardWorkerWebView.CoreWebView2;

        // Primary: sel2_CourseSchedule.aspx via SSO entry
        var primaryNavigated = await NavigateWorkerAndWaitAsync(PortalScripts.ScheduleEntryUrl, 14000);
        if (primaryNavigated &&
            (core.Source ?? string.Empty).Contains("sel2_CourseSchedule", StringComparison.OrdinalIgnoreCase))
        {
            // Switch to 方塊課表 (#RadioButtonList2_1)
            await core.ExecuteScriptAsync(PortalScripts.BuildSwitchToBlockScheduleScript());

            // Poll DevExpress report iframe until rendered
            for (var attempt = 0; attempt < 18; attempt++)
            {
                await Task.Delay(450);
                var raw = await core.ExecuteScriptAsync(PortalScripts.BuildExtractBlockScheduleScript());
                var parsed = ParseScheduleSlotsJson(raw, out var isReady);
                if (isReady && parsed.Count > 0)
                {
                    return (parsed, "選課課表 sel2_CourseSchedule");
                }
            }
        }

        // Fallback: sel-5-2.asp (current semester schedule) when outside selection period
        if (!await NavigateWorkerAndWaitAsync(PortalScripts.FallbackScheduleUrl, 10000))
        {
            return (slots, "本學期上課課程表 sel-5-2");
        }

        await Task.Delay(300);
        var fallbackRaw = await core.ExecuteScriptAsync(PortalScripts.BuildExtractFallbackScheduleScript());
        slots = ParseScheduleSlotsJson(fallbackRaw, out _);
        return (slots, "本學期上課課程表 sel-5-2");
    }

    private static List<ScheduleSlot> ParseScheduleSlotsJson(string? raw, out bool isReady)
    {
        isReady = false;
        var list = new List<ScheduleSlot>();
        if (string.IsNullOrWhiteSpace(raw) || raw == "null") return list;

        try
        {
            using var doc = JsonDocument.Parse(raw);
            var root = doc.RootElement;
            if (root.TryGetProperty("ready", out var r) && r.ValueKind == JsonValueKind.True)
            {
                isReady = true;
            }
            if (root.TryGetProperty("slots", out var arr) && arr.ValueKind == JsonValueKind.Array)
            {
                foreach (var item in arr.EnumerateArray())
                {
                    list.Add(new ScheduleSlot
                    {
                        PeriodCode = item.TryGetProperty("periodCode", out var pc) ? pc.GetString() ?? "" : "",
                        DayIndex = item.TryGetProperty("dayIndex", out var di) ? di.GetInt32() : 0,
                        CourseCode = item.TryGetProperty("courseCode", out var cc) ? cc.GetString() ?? "" : "",
                        CourseName = item.TryGetProperty("courseName", out var cn) ? cn.GetString() ?? "" : "",
                        Room = item.TryGetProperty("room", out var rm) ? rm.GetString() ?? "" : ""
                    });
                }
            }
        }
        catch
        {
            // Ignore JSON parse errors.
        }
        return list;
    }

    private async Task<List<ScoreRow>> FetchScoreRowsAsync()
    {
        var list = new List<ScoreRow>();
        var core = DashboardWorkerWebView.CoreWebView2;

        if (!await NavigateWorkerAndWaitAsync(PortalScripts.ScoreEntryUrl, 14000))
        {
            return list;
        }

        await Task.Delay(350);

        if (!(core.Source ?? string.Empty).Contains("mcu221", StringComparison.OrdinalIgnoreCase))
        {
            return list;
        }

        var raw = await core.ExecuteScriptAsync(PortalScripts.BuildExtractScoreDataScript());
        if (string.IsNullOrWhiteSpace(raw) || raw == "null") return list;

        try
        {
            using var doc = JsonDocument.Parse(raw);
            var root = doc.RootElement;
            if (root.TryGetProperty("rows", out var arr) && arr.ValueKind == JsonValueKind.Array)
            {
                foreach (var item in arr.EnumerateArray())
                {
                    list.Add(new ScoreRow
                    {
                        Category = item.TryGetProperty("category", out var c) ? c.GetString() ?? "" : "",
                        CourseCode = item.TryGetProperty("courseCode", out var cc) ? cc.GetString() ?? "" : "",
                        CourseName = item.TryGetProperty("courseName", out var cn) ? cn.GetString() ?? "" : "",
                        Credits = item.TryGetProperty("credits", out var cr) ? cr.GetString() ?? "" : "",
                        Regular = item.TryGetProperty("regular", out var reg) ? reg.GetString() ?? "" : "",
                        Midterm = item.TryGetProperty("midterm", out var mid) ? mid.GetString() ?? "" : "",
                        Final = item.TryGetProperty("finalScore", out var fin) ? fin.GetString() ?? "" : "",
                        OverAbsence = item.TryGetProperty("overAbsence", out var oa) ? oa.GetString() ?? "" : "",
                        Semester = item.TryGetProperty("semester", out var sem) ? sem.GetString() ?? "" : "",
                        Grade = item.TryGetProperty("grade", out var gr) ? gr.GetString() ?? "" : ""
                    });
                }
            }
        }
        catch
        {
            // Ignore parse errors.
        }
        return list;
    }

    // === Theme Management (Student System ONLY — Moodle stays 100% native original) ===

    private static string? ParseJsonProperty(string? rawJson, string propertyName)
    {
        if (string.IsNullOrWhiteSpace(rawJson) || rawJson == "null") return null;
        try
        {
            using var doc = JsonDocument.Parse(rawJson);
            if (doc.RootElement.ValueKind == JsonValueKind.Object &&
                doc.RootElement.TryGetProperty(propertyName, out var prop) &&
                prop.ValueKind == JsonValueKind.String)
            {
                return prop.GetString();
            }
        }
        catch { }
        return null;
    }

    private async Task RegisterThemeScriptAsync(PortalTabContext ctx, StudentThemeMode mode)
    {
        if (ctx.WebView?.CoreWebView2 is null || ctx.Portal != PortalKind.Student) return;

        if (!string.IsNullOrEmpty(ctx.ThemeScriptId))
        {
            ctx.WebView.CoreWebView2.RemoveScriptToExecuteOnDocumentCreated(ctx.ThemeScriptId);
            ctx.ThemeScriptId = null;
        }

        if (mode != StudentThemeMode.Original)
        {
            var script = PortalScripts.BuildStudentThemeScript(mode);
            ctx.ThemeScriptId = await ctx.WebView.CoreWebView2.AddScriptToExecuteOnDocumentCreatedAsync(script);
        }
    }

    private async Task ApplyThemeNowAsync(PortalTabContext ctx, StudentThemeMode mode)
    {
        if (ctx.WebView?.CoreWebView2 is null || ctx.Portal != PortalKind.Student) return;
        try
        {
            var script = PortalScripts.BuildStudentThemeScript(mode);
            await ctx.WebView.CoreWebView2.ExecuteScriptAsync(script);
        }
        catch { }
    }

    private async Task SetThemeModeAsync(StudentThemeMode mode, bool save)
    {
        _settingsService.Current.StudentTheme = mode;
        if (save) await _settingsService.SaveAsync();
        SyncThemeUiFromSettings();

        foreach (var tab in _tabs.Where(t => t.WebView is not null && t.Portal == PortalKind.Student))
        {
            await RegisterThemeScriptAsync(tab, mode);
            await ApplyThemeNowAsync(tab, mode);
        }
    }

    private void SyncThemeUiFromSettings()
    {
        var mode = _settingsService.Current.StudentTheme;
        RootGrid.RequestedTheme = mode switch
        {
            StudentThemeMode.Dark => ElementTheme.Dark,
            StudentThemeMode.Light => ElementTheme.Light,
            _ => ElementTheme.Default
        };

        ThemeMenuLight.IsChecked = mode == StudentThemeMode.Light;
        ThemeMenuDark.IsChecked = mode == StudentThemeMode.Dark;
        ThemeMenuOriginal.IsChecked = mode == StudentThemeMode.Original;

        TopThemeLabel.Text = mode switch
        {
            StudentThemeMode.Dark => "🌙 深色",
            StudentThemeMode.Original => "🏛️ 原始",
            _ => "☀️ 淺色"
        };

        UpdateTitleBarCaptionColors();
        DashboardControl.ReapplyThemeVisuals();
    }

    private void UpdateTitleBarCaptionColors()
    {
        try
        {
            var titleBar = AppWindow.TitleBar;
            if (titleBar is null) return;

            var isDark = RootGrid.RequestedTheme == ElementTheme.Dark
                || (RootGrid.RequestedTheme == ElementTheme.Default && RootGrid.ActualTheme == ElementTheme.Dark);

            titleBar.ButtonBackgroundColor = Colors.Transparent;
            titleBar.ButtonInactiveBackgroundColor = Colors.Transparent;

            if (isDark)
            {
                titleBar.ButtonForegroundColor = Color.FromArgb(255, 244, 244, 245);
                titleBar.ButtonHoverForegroundColor = Colors.White;
                titleBar.ButtonHoverBackgroundColor = Color.FromArgb(28, 255, 255, 255);
                titleBar.ButtonPressedForegroundColor = Colors.White;
                titleBar.ButtonPressedBackgroundColor = Color.FromArgb(48, 255, 255, 255);
                titleBar.ButtonInactiveForegroundColor = Color.FromArgb(140, 244, 244, 245);
            }
            else
            {
                titleBar.ButtonForegroundColor = Color.FromArgb(255, 24, 24, 27);
                titleBar.ButtonHoverForegroundColor = Colors.Black;
                titleBar.ButtonHoverBackgroundColor = Color.FromArgb(22, 0, 0, 0);
                titleBar.ButtonPressedForegroundColor = Colors.Black;
                titleBar.ButtonPressedBackgroundColor = Color.FromArgb(40, 0, 0, 0);
                titleBar.ButtonInactiveForegroundColor = Color.FromArgb(135, 24, 24, 27);
            }
        }
        catch
        {
            // Ignore on unsupported systems.
        }
    }

    private PortalTabContext? GetSelectedTabContext() =>
        (MainTabView.SelectedItem as TabViewItem)?.Tag as PortalTabContext;

    private void UpdateActiveTabUi()
    {
        var active = GetSelectedTabContext();
        var isDashboard = active is null || active.Portal == PortalKind.Dashboard;

        DashboardControl.Visibility = isDashboard ? Visibility.Visible : Visibility.Collapsed;
        DashboardBreadcrumbBar.Visibility = isDashboard ? Visibility.Visible : Visibility.Collapsed;
        WebAddressBar.Visibility = isDashboard ? Visibility.Collapsed : Visibility.Visible;

        foreach (var tab in _tabs.Where(t => t.WebView is not null))
        {
            tab.WebView!.Visibility = tab == active ? Visibility.Visible : Visibility.Collapsed;
        }

        if (active is null || active.WebView is null) return;

        ProfileBadgeText.Text = active.Portal == PortalKind.Student
            ? "獨立環境：學生系統"
            : "獨立環境：Moodle";
        AddressBox.Text = active.WebView.CoreWebView2?.Source ?? string.Empty;
        UpdateNavButtons(active);
    }

    private void UpdateNavButtons(PortalTabContext ctx)
    {
        var core = ctx.WebView?.CoreWebView2;
        BackButton.IsEnabled = core?.CanGoBack == true;
        ForwardButton.IsEnabled = core?.CanGoForward == true;
    }

    private void ShowInfoBar(string title, string message, InfoBarSeverity severity)
    {
        StatusInfoBar.Title = title;
        StatusInfoBar.Message = message;
        StatusInfoBar.Severity = severity;
        StatusInfoBar.IsOpen = true;
    }

    // === Top Menu & Tab Event Handlers ===

    private void MainTabView_SelectionChanged(object sender, SelectionChangedEventArgs e) => UpdateActiveTabUi();

    private void MainTabView_TabCloseRequested(TabView sender, TabViewTabCloseRequestedEventArgs args)
    {
        if (args.Tab.Tag is not PortalTabContext ctx || ctx.IsPinned) return;
        MainTabView.TabItems.Remove(args.Tab);
        _tabs.Remove(ctx);
        if (ctx.WebView is not null)
        {
            ContentHostGrid.Children.Remove(ctx.WebView);
            ctx.WebView.Close();
        }
        UpdateActiveTabUi();
    }

    private void MenuGoDashboard_Click(object sender, RoutedEventArgs e)
    {
        if (_dashboardTab is not null) MainTabView.SelectedItem = _dashboardTab.TabItem;
    }

    private void MenuGoStudent_Click(object sender, RoutedEventArgs e)
    {
        if (_studentMainTab is not null) MainTabView.SelectedItem = _studentMainTab.TabItem;
    }

    private void MenuGoMoodle_Click(object sender, RoutedEventArgs e)
    {
        if (_moodleMainTab is not null) MainTabView.SelectedItem = _moodleMainTab.TabItem;
    }

    private async void MenuOpenAttendance_Click(object sender, RoutedEventArgs e) => await OpenAttendanceTabAsync(null);
    private async void MenuOpenScores_Click(object sender, RoutedEventArgs e) => await OpenStudentSubTabAsync(PortalScripts.ScoreEntryUrl, "成績查詢系統", "\uE9D2");
    private async void MenuOpenSchedule_Click(object sender, RoutedEventArgs e) => await OpenStudentSubTabAsync(PortalScripts.ScheduleEntryUrl, "選課課表查詢", "\uE787");
    private async void MenuSyncAll_Click(object sender, RoutedEventArgs e) => await TriggerFullDashboardSyncAsync(forceReloadDefault: true);

    private async void MenuClearStudentCookie_Click(object sender, RoutedEventArgs e)
    {
        if (_studentMainTab?.WebView?.CoreWebView2 is null) return;
        _studentMainTab.WebView.CoreWebView2.CookieManager.DeleteAllCookies();
        _studentCookieRecoveryCount = 0;
        _hasInitialDashboardSynced = false;
        ShowInfoBar("已清除學生系統 Cookie", "已清空學生系統獨立環境 Cookie 並重新登入（Moodle 不受影響）。", InfoBarSeverity.Success);
        await Task.Delay(120);
        _studentMainTab.WebView.CoreWebView2.Navigate(PortalScripts.StudentSystemUrl);
    }

    private async void MenuClearMoodleCookie_Click(object sender, RoutedEventArgs e)
    {
        if (_moodleMainTab?.WebView?.CoreWebView2 is null) return;
        _moodleMainTab.WebView.CoreWebView2.CookieManager.DeleteAllCookies();
        _moodleRedirectedAfterLogin = false;
        ShowInfoBar("已清除 Moodle Cookie", "已清空 Moodle 獨立環境 Cookie 並重新登入（學生系統不受影響）。", InfoBarSeverity.Success);
        await Task.Delay(120);
        _moodleMainTab.WebView.CoreWebView2.Navigate(PortalScripts.MoodleHomeUrl);
    }

    private async void ThemeMenuItem_Click(object sender, RoutedEventArgs e)
    {
        var tag = (sender as FrameworkElement)?.Tag?.ToString();
        var mode = tag switch
        {
            "1" => StudentThemeMode.Dark,
            "2" => StudentThemeMode.Original,
            _ => StudentThemeMode.Light
        };
        await SetThemeModeAsync(mode, save: true);
    }

    private async void TopThemeCycleButton_Click(object sender, RoutedEventArgs e)
    {
        var next = _settingsService.Current.StudentTheme switch
        {
            StudentThemeMode.Light => StudentThemeMode.Dark,
            StudentThemeMode.Dark => StudentThemeMode.Original,
            _ => StudentThemeMode.Light
        };
        await SetThemeModeAsync(next, save: true);
    }

    private void BackButton_Click(object sender, RoutedEventArgs e)
    {
        var core = GetSelectedTabContext()?.WebView?.CoreWebView2;
        if (core?.CanGoBack == true) core.GoBack();
    }

    private void ForwardButton_Click(object sender, RoutedEventArgs e)
    {
        var core = GetSelectedTabContext()?.WebView?.CoreWebView2;
        if (core?.CanGoForward == true) core.GoForward();
    }

    private void ReloadButton_Click(object sender, RoutedEventArgs e) =>
        GetSelectedTabContext()?.WebView?.CoreWebView2?.Reload();

    private void HomeButton_Click(object sender, RoutedEventArgs e)
    {
        var ctx = GetSelectedTabContext();
        if (ctx?.WebView?.CoreWebView2 is null) return;
        var homeUrl = ctx.Portal == PortalKind.Student
            ? PortalScripts.StudentSystemUrl
            : PortalScripts.MoodleHomeUrl;
        ctx.WebView.CoreWebView2.Navigate(homeUrl);
    }

    private void AddressBox_KeyDown(object sender, KeyRoutedEventArgs e)
    {
        if (e.Key != VirtualKey.Enter) return;
        var ctx = GetSelectedTabContext();
        if (ctx?.WebView?.CoreWebView2 is null) return;

        var raw = AddressBox.Text.Trim();
        if (string.IsNullOrEmpty(raw)) return;
        if (!raw.StartsWith("http://", StringComparison.OrdinalIgnoreCase) &&
            !raw.StartsWith("https://", StringComparison.OrdinalIgnoreCase))
        {
            raw = "https://" + raw;
        }
        if (Uri.TryCreate(raw, UriKind.Absolute, out _))
        {
            ctx.WebView.CoreWebView2.Navigate(raw);
        }
    }

    private void ClearCookieButton_Click(object sender, RoutedEventArgs e)
    {
        var ctx = GetSelectedTabContext();
        if (ctx?.Portal == PortalKind.Moodle) MenuClearMoodleCookie_Click(sender, e);
        else MenuClearStudentCookie_Click(sender, e);
    }

    private async void AutoFillButton_Click(object sender, RoutedEventArgs e)
    {
        var ctx = GetSelectedTabContext();
        if (ctx is null || ctx.Portal == PortalKind.Dashboard)
        {
            if (_studentMainTab is not null) await TryAutoFillAndLoginStudentAsync(_studentMainTab, forceManual: true);
            if (_moodleMainTab is not null) await TryAutoFillAndLoginMoodleAsync(_moodleMainTab, forceManual: true);
            return;
        }

        if (ctx.Portal == PortalKind.Student) await TryAutoFillAndLoginStudentAsync(ctx, forceManual: true);
        else if (ctx.Portal == PortalKind.Moodle) await TryAutoFillAndLoginMoodleAsync(ctx, forceManual: true);
    }

    private async void SettingsButton_Click(object sender, RoutedEventArgs e)
    {
        await _dialogLock.WaitAsync();
        try
        {
            var dialog = new SettingsDialog(_settingsService)
            {
                XamlRoot = RootGrid.XamlRoot
            };
            await dialog.ShowAsync();

            if (dialog.Saved)
            {
                _studentLoginFailed = false;
                _studentAutoLoginSubmitted = false;
                _moodleLoginFailed = false;
                _moodleAutoLoginSubmitted = false;
                await SetThemeModeAsync(_settingsService.Current.StudentTheme, save: false);
                ShowInfoBar("設定已儲存", "帳密已透過 Windows DPAPI 加密儲存，並立即觸發雙系統自動登入。", InfoBarSeverity.Success);

                if (_studentMainTab is not null) await TryAutoFillAndLoginStudentAsync(_studentMainTab, forceManual: false);
                if (_moodleMainTab is not null) await TryAutoFillAndLoginMoodleAsync(_moodleMainTab, forceManual: false);
            }
        }
        finally
        {
            _dialogLock.Release();
        }
    }
}
