using System.Text.Json;

namespace DuplexHelper.Core;

/// <summary>User choices remembered between launches, stored as JSON.</summary>
public sealed class AppSettings
{
    public bool AddBlankBack { get; set; } = true;
    public bool ReverseSide2 { get; set; }
    public bool Side2TopsUp { get; set; }
    public bool ShowPrintDialog { get; set; } = true;
    public string PrinterName { get; set; } = "";
    public bool HasSeenWelcome { get; set; }

    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    /// <summary>%APPDATA%\DuplexHelper\settings.json</summary>
    public static string DefaultPath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "DuplexHelper", "settings.json");

    public static AppSettings Load(string path)
    {
        try
        {
            if (File.Exists(path))
                return JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(path), JsonOptions) ?? new AppSettings();
        }
        catch (Exception e) when (e is IOException or JsonException or UnauthorizedAccessException)
        {
            // A damaged settings file falls back to the defaults.
        }
        return new AppSettings();
    }

    public void Save(string path)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            File.WriteAllText(path, JsonSerializer.Serialize(this, JsonOptions));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            // Not being able to save settings should never stop printing.
        }
    }

    public void ResetPaperOptions()
    {
        AddBlankBack = true;
        ReverseSide2 = false;
        Side2TopsUp = false;
        ShowPrintDialog = true;
    }
}
