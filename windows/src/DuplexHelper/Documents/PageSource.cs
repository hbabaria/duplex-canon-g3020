using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using global::Windows.Data.Pdf;
using global::Windows.Storage.Streams;

namespace DuplexHelper.Documents;

/// <summary>One printable page, whatever file it came from.</summary>
public abstract class PageSource
{
    /// <summary>A4 in device-independent pixels (1/96 inch).</summary>
    public static readonly Size A4 = new(793.7, 1122.5);

    /// <summary>Page size in device-independent pixels.</summary>
    public abstract Size Size { get; }

    /// <summary>A visual of the whole page at its own size, for printing.</summary>
    public abstract Visual CreatePrintVisual();

    /// <summary>
    /// Does any slow work needed before <see cref="CreatePrintVisual"/> can run without waiting.
    /// Must be awaited on the UI thread before printing or saving.
    /// </summary>
    public virtual Task PrepareAsync() => Task.CompletedTask;

    /// <summary>A bitmap of the page on white, without blocking the UI thread.</summary>
    public virtual Task<BitmapSource> RenderBitmapAsync(double dpi) => Task.FromResult(RenderBitmap(dpi));

    /// <summary>A bitmap of the page on white, at the given resolution.</summary>
    public virtual BitmapSource RenderBitmap(double dpi)
    {
        var size = Size;
        int width = Math.Max(1, (int)Math.Round(size.Width * dpi / 96));
        int height = Math.Max(1, (int)Math.Round(size.Height * dpi / 96));
        var bitmap = new RenderTargetBitmap(width, height, dpi, dpi, PixelFormats.Pbgra32);
        bitmap.Render(WhiteBackground(size));
        bitmap.Render(CreatePrintVisual());
        bitmap.Freeze();
        return bitmap;
    }

    protected static DrawingVisual WhiteBackground(Size size)
    {
        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
            dc.DrawRectangle(Brushes.White, null, new Rect(size));
        return visual;
    }

    protected static DrawingVisual ImageVisual(ImageSource image, Size size)
    {
        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
            dc.DrawImage(image, new Rect(size));
        return visual;
    }
}

/// <summary>
/// A page of a PDF, rendered by Windows' built-in PDF engine. Rendering is asynchronous,
/// so the print-quality image is made in <see cref="PrepareAsync"/> and kept as PNG.
/// </summary>
public sealed class PdfPageSource(PdfDocument document, uint index) : PageSource
{
    /// <summary>PDF pages print as 300 dpi images, the G3020's standard quality.</summary>
    private const double PrintDpi = 300;

    private readonly PdfDocument _document = document; // keeps the document alive
    private readonly PdfPage _page = document.GetPage(index);
    private byte[]? _printPng;

    public override Size Size => new(_page.Size.Width, _page.Size.Height);

    private async Task<byte[]> RenderPngAsync(double dpi)
    {
        var size = Size;
        var options = new PdfPageRenderOptions
        {
            DestinationWidth = (uint)Math.Max(1, Math.Round(size.Width * dpi / 96)),
            DestinationHeight = (uint)Math.Max(1, Math.Round(size.Height * dpi / 96)),
        };
        using var stream = new InMemoryRandomAccessStream();
        await _page.RenderToStreamAsync(stream, options);
        stream.Seek(0);
        using var source = stream.AsStreamForRead();
        using var copy = new MemoryStream();
        await source.CopyToAsync(copy);
        return copy.ToArray();
    }

    private static BitmapSource Decode(byte[] png, int? width = null)
    {
        var image = new BitmapImage();
        image.BeginInit();
        image.StreamSource = new MemoryStream(png);
        image.CacheOption = BitmapCacheOption.OnLoad;
        if (width is int w) image.DecodePixelWidth = w;
        image.EndInit();
        image.Freeze();
        return image;
    }

    public override async Task PrepareAsync() => _printPng ??= await RenderPngAsync(PrintDpi);

    public override async Task<BitmapSource> RenderBitmapAsync(double dpi) =>
        _printPng is not null && dpi <= PrintDpi
            ? Decode(_printPng, (int)Math.Max(1, Math.Round(Size.Width * dpi / 96)))
            : Decode(await RenderPngAsync(dpi));

    public override BitmapSource RenderBitmap(double dpi) =>
        _printPng is not null
            ? Decode(_printPng, dpi < PrintDpi ? (int)Math.Max(1, Math.Round(Size.Width * dpi / 96)) : null)
            : throw new InvalidOperationException("Call PrepareAsync before rendering a PDF page synchronously.");

    public override Visual CreatePrintVisual() => ImageVisual(RenderBitmap(PrintDpi), Size);

    public override string ToString() => $"PDF page {_page.Index + 1} of {_document.PageCount}";
}

/// <summary>A picture centred on an A4 page with a 1 cm margin, turned sideways if wider than tall.</summary>
public sealed class ImagePageSource(BitmapSource image) : PageSource
{
    private const double Margin = 37.8; // 1 cm

    public override Size Size => A4;

    public override Visual CreatePrintVisual()
    {
        var page = new Rect(A4);
        var area = Rect.Inflate(page, -Margin, -Margin);
        double width = image.PixelWidth, height = image.PixelHeight;
        bool landscape = width > height;
        double turnedWidth = landscape ? height : width;
        double turnedHeight = landscape ? width : height;
        double scale = Math.Min(area.Width / turnedWidth, area.Height / turnedHeight);
        double drawWidth = width * scale, drawHeight = height * scale;

        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
        {
            dc.PushTransform(new TranslateTransform(page.Width / 2, page.Height / 2));
            if (landscape) dc.PushTransform(new RotateTransform(90));
            dc.DrawImage(image, new Rect(-drawWidth / 2, -drawHeight / 2, drawWidth, drawHeight));
        }
        return visual;
    }
}

/// <summary>A page already rendered to PNG (text, RTF), with its page size.</summary>
public sealed class RasterPageSource(byte[] png, Size size) : PageSource
{
    public override Size Size => size;

    private BitmapImage Decode(int? width = null)
    {
        var image = new BitmapImage();
        image.BeginInit();
        image.StreamSource = new MemoryStream(png);
        image.CacheOption = BitmapCacheOption.OnLoad;
        if (width is int w) image.DecodePixelWidth = w;
        image.EndInit();
        image.Freeze();
        return image;
    }

    public override Visual CreatePrintVisual() => ImageVisual(Decode(), Size);

    public override BitmapSource RenderBitmap(double dpi)
    {
        if (dpi >= 300) return base.RenderBitmap(dpi);
        // Thumbnails: decode straight to the small size, then put on white.
        var small = Decode((int)Math.Max(1, Math.Round(Size.Width * dpi / 96)));
        var bitmap = new RenderTargetBitmap(small.PixelWidth, small.PixelHeight, dpi, dpi, PixelFormats.Pbgra32);
        bitmap.Render(WhiteBackground(Size));
        bitmap.Render(ImageVisual(small, Size));
        bitmap.Freeze();
        return bitmap;
    }
}

/// <summary>A page drawn in code (the test print).</summary>
public sealed class VisualPageSource(Func<Visual> draw, Size size) : PageSource
{
    public override Size Size => size;
    public override Visual CreatePrintVisual() => draw();
}

/// <summary>An empty page.</summary>
public sealed class BlankPageSource(Size size) : PageSource
{
    public override Size Size => size;
    public override Visual CreatePrintVisual() => new DrawingVisual();
}
