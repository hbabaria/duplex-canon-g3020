using System.IO;
using System.Text;
using System.Windows;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using global::Windows.Data.Pdf;
using global::Windows.Storage;

namespace DuplexHelper.Documents;

/// <summary>A problem turning a file into printable pages, with a message for the user.</summary>
public sealed class DocumentException(string message) : Exception(message);

public sealed record LoadedFile(string? Path, string Name, IReadOnlyList<PageSource> Pages);

/// <summary>Turns supported files into pages.</summary>
public static class DocumentLoader
{
    public static readonly string[] ImageExtensions =
        [".jpg", ".jpeg", ".png", ".heic", ".heif", ".tif", ".tiff", ".gif", ".webp", ".bmp"];

    public static readonly string[] TextExtensions =
        [".txt", ".text", ".log", ".md", ".csv", ".json", ".xml", ".ini", ".cfg"];

    public static readonly string[] OfficeExtensions =
        [".doc", ".docx", ".odt", ".html", ".htm", ".xls", ".xlsx", ".ods", ".ppt", ".pptx", ".odp"];

    /// <summary>Filter for the Open dialog.</summary>
    public static string OpenFilter
    {
        get
        {
            var all = new[] { ".pdf", ".rtf" }.Concat(ImageExtensions).Concat(TextExtensions).Concat(OfficeExtensions);
            return $"Documents and pictures|{string.Join(";", all.Select(e => "*" + e))}|All files|*.*";
        }
    }

    private const double TextMargin = 75.6; // 2 cm

    public static async Task<LoadedFile> LoadAsync(string path, Window owner)
    {
        var name = System.IO.Path.GetFileName(path);
        if (!File.Exists(path))
            throw new DocumentException($"“{name}” couldn't be found. It may have been moved or deleted.");

        var ext = System.IO.Path.GetExtension(path).ToLowerInvariant();
        IReadOnlyList<PageSource> pages;
        if (ext == ".pdf")
            pages = await LoadPdfAsync(path, name, owner);
        else if (ImageExtensions.Contains(ext))
            pages = [LoadImage(path, name, ext)];
        else if (TextExtensions.Contains(ext))
            pages = await PaginateAsync(TextDocument(path, name));
        else if (ext == ".rtf")
            pages = await PaginateAsync(RtfDocument(path, name));
        else if (OfficeExtensions.Contains(ext) || OfficeConverter.LibreOfficePath is not null)
            pages = await LoadPdfAsync(await OfficeConverter.ToPdfAsync(path), name, owner);
        else
            throw new DocumentException(
                $"Duplex Helper can't open “{name}”. Save it as a PDF first, or install LibreOffice to open more kinds of file.");

        if (pages.Count == 0) throw new DocumentException($"“{name}” has no pages to print.");
        return new LoadedFile(path, name, pages);
    }

    // PDF

    private const int WrongPassword = unchecked((int)0x8007052B);

    private static async Task<IReadOnlyList<PageSource>> LoadPdfAsync(string path, string name, Window owner)
    {
        PdfDocument document;
        try
        {
            var file = await StorageFile.GetFileFromPathAsync(System.IO.Path.GetFullPath(path));
            try
            {
                document = await PdfDocument.LoadFromFileAsync(file);
            }
            catch (Exception e) when (e.HResult == WrongPassword)
            {
                document = await AskForPasswordAsync(file, name, owner);
            }
        }
        catch (DocumentException)
        {
            throw;
        }
        catch (Exception)
        {
            throw new DocumentException(
                $"“{name}” couldn't be read. It may be damaged, still downloading, or not really a PDF.");
        }

        var pages = new List<PageSource>();
        for (uint i = 0; i < document.PageCount; i++)
            pages.Add(new PdfPageSource(document, i));
        return pages;
    }

    private static async Task<PdfDocument> AskForPasswordAsync(StorageFile file, string name, Window owner)
    {
        for (int attempt = 0; attempt < 3; attempt++)
        {
            var password = PasswordPrompt.Ask(owner, name, retry: attempt > 0);
            if (password is null) break;
            try
            {
                return await PdfDocument.LoadFromFileAsync(file, password);
            }
            catch (Exception e) when (e.HResult == WrongPassword)
            {
                // Ask again.
            }
        }
        throw new DocumentException(
            $"“{name}” is protected with a password. Open it in your PDF reader, enter the password, print it to “Microsoft Print to PDF”, and add the new copy.");
    }

    // Pictures

    private static ImagePageSource LoadImage(string path, string name, string ext)
    {
        try
        {
            var decoder = BitmapDecoder.Create(new Uri(System.IO.Path.GetFullPath(path)),
                BitmapCreateOptions.IgnoreColorProfile, BitmapCacheOption.OnLoad);
            BitmapSource image = decoder.Frames[0];

            // Respect the camera's orientation tag.
            if (decoder.Frames[0].Metadata is BitmapMetadata metadata &&
                metadata.ContainsQuery("System.Photo.Orientation") &&
                metadata.GetQuery("System.Photo.Orientation") is ushort orientation)
            {
                double angle = orientation switch { 3 => 180, 6 => 90, 8 => 270, _ => 0 };
                if (angle != 0) image = new TransformedBitmap(image, new RotateTransform(angle));
            }

            // Very large photos are scaled down; 4000 pixels is plenty for A4.
            double largest = Math.Max(image.PixelWidth, image.PixelHeight);
            if (largest > 4000) image = new TransformedBitmap(image, new ScaleTransform(4000 / largest, 4000 / largest));

            image.Freeze();
            return new ImagePageSource(image);
        }
        catch (Exception e) when (e is NotSupportedException or FileFormatException or IOException or ArgumentException or InvalidOperationException)
        {
            var hint = ext switch
            {
                ".heic" or ".heif" => " Install “HEIF Image Extensions” from the Microsoft Store so Windows can read HEIC photos.",
                ".webp" => " Install “Webp Image Extensions” from the Microsoft Store so Windows can read WebP pictures.",
                _ => "",
            };
            throw new DocumentException($"“{name}” couldn't be read as a picture.{hint}");
        }
    }

    // Text and RTF

    private static FlowDocument TextDocument(string path, string name)
    {
        string text;
        try
        {
            var bytes = File.ReadAllBytes(path);
            try
            {
                text = new UTF8Encoding(false, throwOnInvalidBytes: true).GetString(bytes).TrimStart('﻿');
            }
            catch (DecoderFallbackException)
            {
                text = Encoding.Latin1.GetString(bytes);
            }
        }
        catch (IOException)
        {
            throw new DocumentException($"“{name}” couldn't be read.");
        }
        if (string.IsNullOrWhiteSpace(text)) throw new DocumentException($"“{name}” is empty.");

        var paragraph = new Paragraph { Margin = new Thickness(0), LineHeight = 16 };
        var lines = text.Replace("\r\n", "\n").Split('\n');
        for (int i = 0; i < lines.Length; i++)
        {
            if (i > 0) paragraph.Inlines.Add(new LineBreak());
            paragraph.Inlines.Add(new Run(lines[i].Replace("\t", "    ")));
        }
        var document = new FlowDocument(paragraph)
        {
            FontFamily = new FontFamily("Consolas"),
            FontSize = 13.33, // 10 pt
        };
        return document;
    }

    private static FlowDocument RtfDocument(string path, string name)
    {
        var document = new FlowDocument();
        try
        {
            using var stream = File.OpenRead(path);
            new TextRange(document.ContentStart, document.ContentEnd).Load(stream, DataFormats.Rtf);
        }
        catch (Exception e) when (e is IOException or ArgumentException or InvalidOperationException)
        {
            throw new DocumentException($"“{name}” couldn't be read as RTF.");
        }
        return document;
    }

    /// <summary>Lays a flow document out on A4 pages with 2 cm margins and renders them at 300 dpi.</summary>
    private static async Task<IReadOnlyList<PageSource>> PaginateAsync(FlowDocument document)
    {
        var size = PageSource.A4;
        document.PageWidth = size.Width;
        document.PageHeight = size.Height;
        document.PagePadding = new Thickness(TextMargin);
        document.ColumnWidth = double.PositiveInfinity;
        document.Foreground = Brushes.Black;
        document.Background = Brushes.White;

        var paginator = ((IDocumentPaginatorSource)document).DocumentPaginator;
        paginator.PageSize = size;
        paginator.ComputePageCount();

        var pages = new List<PageSource>();
        const double dpi = 300;
        for (int i = 0; i < paginator.PageCount; i++)
        {
            using var page = paginator.GetPage(i);
            var bitmap = new RenderTargetBitmap((int)Math.Round(size.Width * dpi / 96), (int)Math.Round(size.Height * dpi / 96),
                dpi, dpi, PixelFormats.Pbgra32);
            bitmap.Render(page.Visual);
            var encoder = new PngBitmapEncoder();
            encoder.Frames.Add(BitmapFrame.Create(bitmap));
            using var png = new MemoryStream();
            encoder.Save(png);
            pages.Add(new RasterPageSource(png.ToArray(), size));
            await Dispatcher.Yield(DispatcherPriority.Background);
        }
        return pages;
    }
}
