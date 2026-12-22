using McuPortalHelper.Services;
using Microsoft.UI.Xaml;

namespace McuPortalHelper;

public partial class App : Application
{
    public static SettingsService Settings { get; } = new();
    private Window? _mainWindow;

    public App()
    {
        InitializeComponent();
    }

    protected override async void OnLaunched(LaunchActivatedEventArgs args)
    {
        await Settings.LoadAsync();
        Settings.Current.StudentTheme = McuPortalHelper.Models.StudentThemeMode.Light;
        _mainWindow = new MainWindow(Settings);
        _mainWindow.Activate();
    }
}
