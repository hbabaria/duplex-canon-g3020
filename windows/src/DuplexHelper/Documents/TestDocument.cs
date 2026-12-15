using System.Globalization;
using System.Windows;
using System.Windows.Media;

namespace DuplexHelper.Documents;

/// <summary>The built-in 4-page test print: two sheets, each with a front and a back.</summary>
public static class TestDocument
{
    private sealed record Spec(int Number, string Sheet, bool IsFront);

    private static readonly Spec[] Pages =
    [
        new(1, "A", true),
        new(2, "A", false),
        new(3, "B", true),
        new(4, "B", false),
    ];

    private static readonly Color FrontInk = Color.FromRgb(0x00, 0x61, 0xD9);
    private static readonly Color FrontTint = Color.FromRgb(0xE6, 0xF0, 0xFF);
    private static readonly Color BackInk = Color.FromRgb(0xDB, 0x9E, 0x00);
    private static readonly Color BackTint = Color.FromRgb(0xFF, 0xF2, 0xB3);

    public static LoadedFile Make() =>
        new(null, "Test print", Pages.Select(p => (PageSource)new VisualPageSource(() => Draw(p), PageSource.A4)).ToList());

    /// <summary>Draws one page. Coordinates are in points (1/72 inch), y growing downwards.</summary>
    private static Visual Draw(Spec spec)
    {
        var ink = new SolidColorBrush(spec.IsFront ? FrontInk : BackInk);
        var tint = new SolidColorBrush(spec.IsFront ? FrontTint : BackTint);
        const double width = 595.276, height = 841.89;

        var visual = new DrawingVisual();
        using var dc = visual.RenderOpen();
        dc.PushTransform(new ScaleTransform(96.0 / 72, 96.0 / 72));

        // Tinted page with a thick coloured border.
        dc.DrawRoundedRectangle(tint, new Pen(ink, 6), new Rect(24, 24, width - 48, height - 48), 18, 18);

        // Arrow pointing at the top edge.
        double mid = width / 2;
        var arrow = new StreamGeometry();
        using (var g = arrow.Open())
        {
            g.BeginFigure(new Point(mid, 46), isFilled: true, isClosed: true);
            g.PolyLineTo(
            [
                new(mid + 42, 98), new(mid + 15, 98), new(mid + 15, 138),
                new(mid - 15, 138), new(mid - 15, 98), new(mid - 42, 98),
            ], isStroked: false, isSmoothJoin: false);
        }
        dc.DrawGeometry(ink, null, arrow);

        Centered(dc, "TOP OF PAGE", 146, width, 30, FontWeights.Heavy, ink);
        Centered(dc, spec.Number.ToString(CultureInfo.InvariantCulture), 215, width, 300, FontWeights.Black, ink);
        Centered(dc, $"Sheet {spec.Sheet}, {(spec.IsFront ? "front" : "back")}", 590, width, 40, FontWeights.Bold, Brushes.Black);
        Centered(dc, spec.IsFront ? "Printed in step 1 (side 1)" : "Printed in step 3 (side 2)", 652, width, 20, FontWeights.SemiBold, Brushes.DimGray);
        Centered(dc, spec.IsFront
                ? $"Page {spec.Number + 1} should be on the back of this sheet."
                : $"This should be on the back of page {spec.Number - 1}, the same way up.",
            684, width, 18, FontWeights.Normal, Brushes.DimGray);
        Centered(dc, $"Duplex Helper test print · page {spec.Number} of 4", height - 72, width, 13, FontWeights.Normal, Brushes.Gray);
        return visual;
    }

    private static void Centered(DrawingContext dc, string text, double top, double pageWidth, double size, FontWeight weight, Brush brush)
    {
        var formatted = new FormattedText(text, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight,
            new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, weight, FontStretches.Normal),
            size, brush, pixelsPerDip: 1.0)
        {
            MaxTextWidth = pageWidth - 100,
            TextAlignment = TextAlignment.Center,
        };
        dc.DrawText(formatted, new Point(50, top));
    }
}
