using System.Text.RegularExpressions;

namespace DuplexHelper.Core;

/// <summary>Picks which printer to select.</summary>
public static class PrinterChooser
{
    private static readonly Regex G30x0 = new("G30[0-9]0", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

    /// <summary>True for Canon G30x0 models such as "Canon G3020 series".</summary>
    public static bool IsCanonG30x0(string name) => G30x0.IsMatch(name);

    /// <summary>
    /// The remembered printer if it still exists, else a G30x0, else the system default,
    /// else the first printer. Null when there are none.
    /// </summary>
    public static string? Choose(string? saved, IReadOnlyList<string> available, string? systemDefault)
    {
        if (available.Count == 0) return null;
        if (!string.IsNullOrEmpty(saved) && available.Contains(saved)) return saved;
        var canon = available.FirstOrDefault(IsCanonG30x0);
        if (canon is not null) return canon;
        if (systemDefault is not null && available.Contains(systemDefault)) return systemDefault;
        return available[0];
    }
}
