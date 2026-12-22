using McuPortalHelper.Models;
using McuPortalHelper.Services;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace McuPortalHelper.Views;

public sealed partial class SettingsDialog : ContentDialog
{
    private readonly SettingsService _settingsService;

    public bool Saved { get; private set; }

    public SettingsDialog(SettingsService settingsService)
    {
        _settingsService = settingsService;
        InitializeComponent();
        Loaded += SettingsDialog_Loaded;
    }

    private async void SettingsDialog_Loaded(object sender, RoutedEventArgs e)
    {
        var s = _settingsService.Current;
        StudentUserBox.Text = s.StudentUsername;
        StudentPassBox.Password = await _settingsService.UnprotectAsync(s.StudentPasswordProtected);
        StudentAutoFillSwitch.IsOn = s.StudentAutoFill;
        StudentAutoLoginSwitch.IsOn = s.StudentAutoLogin;

        SameCredsCheckBox.IsChecked = s.UseSameCredentialsForMoodle;
        MoodleUserBox.Text = s.MoodleUsername;
        MoodlePassBox.Password = await _settingsService.UnprotectAsync(s.MoodlePasswordProtected);
        MoodleAutoFillSwitch.IsOn = s.MoodleAutoFill;
        MoodleAutoLoginSwitch.IsOn = s.MoodleAutoLogin;

        AutoFixCookieSwitch.IsOn = s.AutoFixCookieErrors;
        DefaultPortalCombo.SelectedIndex = (int)s.DefaultPortal;
        ThemeModeCombo.SelectedIndex = (int)s.StudentTheme;

        UpdateMoodlePanelVisibility();
    }

    private void SameCredsCheckBox_Changed(object sender, RoutedEventArgs e)
    {
        UpdateMoodlePanelVisibility();
    }

    private void UpdateMoodlePanelVisibility()
    {
        var same = SameCredsCheckBox.IsChecked == true;
        MoodleCredsPanel.Visibility = same ? Visibility.Collapsed : Visibility.Visible;
    }

    private void ClearCredentialsButton_Click(object sender, RoutedEventArgs e)
    {
        StudentUserBox.Text = string.Empty;
        StudentPassBox.Password = string.Empty;
        MoodleUserBox.Text = string.Empty;
        MoodlePassBox.Password = string.Empty;
    }

    private async void ContentDialog_PrimaryButtonClick(ContentDialog sender, ContentDialogButtonClickEventArgs args)
    {
        var deferral = args.GetDeferral();
        try
        {
            var s = _settingsService.Current;
            s.StudentUsername = StudentUserBox.Text.Trim();
            s.StudentPasswordProtected = await _settingsService.ProtectAsync(StudentPassBox.Password);
            s.StudentAutoFill = StudentAutoFillSwitch.IsOn;
            s.StudentAutoLogin = StudentAutoLoginSwitch.IsOn;

            s.UseSameCredentialsForMoodle = SameCredsCheckBox.IsChecked == true;
            s.MoodleUsername = MoodleUserBox.Text.Trim();
            s.MoodlePasswordProtected = await _settingsService.ProtectAsync(MoodlePassBox.Password);
            s.MoodleAutoFill = MoodleAutoFillSwitch.IsOn;
            s.MoodleAutoLogin = MoodleAutoLoginSwitch.IsOn;

            s.AutoFixCookieErrors = AutoFixCookieSwitch.IsOn;
            s.DefaultPortal = DefaultPortalCombo.SelectedIndex switch
            {
                1 => PortalKind.Student,
                2 => PortalKind.Moodle,
                _ => PortalKind.Dashboard
            };
            s.StudentTheme = ThemeModeCombo.SelectedIndex switch
            {
                1 => StudentThemeMode.Dark,
                2 => StudentThemeMode.Original,
                _ => StudentThemeMode.Light
            };

            await _settingsService.SaveAsync();
            Saved = true;
        }
        finally
        {
            deferral.Complete();
        }
    }
}
