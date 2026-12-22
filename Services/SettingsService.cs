using System.Runtime.InteropServices.WindowsRuntime;
using System.Text;
using System.Text.Json;
using McuPortalHelper.Models;
using Windows.Security.Cryptography.DataProtection;

namespace McuPortalHelper.Services;

public sealed class SettingsService
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true
    };

    public string AppDataFolder { get; }
    public string SettingsPath { get; }
    public string StudentProfileFolder { get; }
    public string MoodleProfileFolder { get; }

    public AppSettings Current { get; private set; } = new();

    public SettingsService()
    {
        AppDataFolder = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "McuPortalHelper");
        SettingsPath = Path.Combine(AppDataFolder, "settings.json");
        StudentProfileFolder = Path.Combine(AppDataFolder, "Profiles", "Student");
        MoodleProfileFolder = Path.Combine(AppDataFolder, "Profiles", "Moodle");

        Directory.CreateDirectory(AppDataFolder);
        Directory.CreateDirectory(StudentProfileFolder);
        Directory.CreateDirectory(MoodleProfileFolder);
    }

    public async Task LoadAsync()
    {
        try
        {
            if (File.Exists(SettingsPath))
            {
                var json = await File.ReadAllTextAsync(SettingsPath, Encoding.UTF8);
                var loaded = JsonSerializer.Deserialize<AppSettings>(json, JsonOptions);
                if (loaded is not null)
                {
                    Current = loaded;
                    return;
                }
            }
        }
        catch
        {
            // Fall back to default settings if corrupted.
        }

        Current = new AppSettings();
    }

    public async Task SaveAsync()
    {
        Directory.CreateDirectory(AppDataFolder);
        var json = JsonSerializer.Serialize(Current, JsonOptions);
        await File.WriteAllTextAsync(SettingsPath, json, Encoding.UTF8);
    }

    public async Task<string> ProtectAsync(string plainText)
    {
        if (string.IsNullOrEmpty(plainText))
        {
            return string.Empty;
        }

        var provider = new DataProtectionProvider("LOCAL=user");
        var inputBuffer = Encoding.UTF8.GetBytes(plainText).AsBuffer();
        var protectedBuffer = await provider.ProtectAsync(inputBuffer);
        return Convert.ToBase64String(protectedBuffer.ToArray());
    }

    public async Task<string> UnprotectAsync(string protectedBase64)
    {
        if (string.IsNullOrWhiteSpace(protectedBase64))
        {
            return string.Empty;
        }

        try
        {
            var provider = new DataProtectionProvider();
            var encryptedBytes = Convert.FromBase64String(protectedBase64);
            var unprotectedBuffer = await provider.UnprotectAsync(encryptedBytes.AsBuffer());
            return Encoding.UTF8.GetString(unprotectedBuffer.ToArray());
        }
        catch
        {
            return string.Empty;
        }
    }

    public async Task<(string Username, string Password)> GetStudentCredentialsAsync()
    {
        var password = await UnprotectAsync(Current.StudentPasswordProtected);
        return (Current.StudentUsername.Trim(), password);
    }

    public async Task<(string Username, string Password)> GetMoodleCredentialsAsync()
    {
        if (Current.UseSameCredentialsForMoodle)
        {
            return await GetStudentCredentialsAsync();
        }

        var password = await UnprotectAsync(Current.MoodlePasswordProtected);
        return (Current.MoodleUsername.Trim(), password);
    }
}
