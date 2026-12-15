using System.IO;
using System.Printing;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using DuplexHelper.Core;
using DuplexHelper.Documents;

namespace DuplexHelper.Printing;

public enum PrintOutcome { Printed, Cancelled, PrinterMissing, Failed }

/// <summary>Finds printers and prints pages at actual size, portrait, on A4 plain paper, one-sided.</summary>
public static class PrintService
{
    private static readonly EnumeratedPrintQueueTypes[] QueueTypes =
        [EnumeratedPrintQueueTypes.Local, EnumeratedPrintQueueTypes.Connections];

    public static IReadOnlyList<string> PrinterNames()
    {
        try
        {
            var server = new LocalPrintServer();
            return server.GetPrintQueues(QueueTypes).Select(q => q.FullName).Distinct().ToList();
        }
        catch (Exception e) when (e is PrintSystemException or InvalidOperationException)
        {
            return [];
        }
    }

    public static string? DefaultPrinterName()
    {
        try { return LocalPrintServer.GetDefaultPrintQueue().FullName; }
        catch (Exception e) when (e is PrintSystemException or InvalidOperationException) { return null; }
    }

    private static PrintQueue? FindQueue(string name)
    {
        try
        {
            var server = new LocalPrintServer();
            return server.GetPrintQueues(QueueTypes).FirstOrDefault(q => q.FullName == name);
        }
        catch (Exception e) when (e is PrintSystemException or InvalidOperationException)
        {
            return null;
        }
    }

    private static PrintTicket BuildTicket(PrintQueue queue)
    {
        var wanted = new PrintTicket
        {
            PageMediaSize = new PageMediaSize(PageMediaSizeName.ISOA4, PageSource.A4.Width, PageSource.A4.Height),
            PageOrientation = PageOrientation.Portrait,
            PageMediaType = PageMediaType.Plain,
            Duplexing = Duplexing.OneSided,
            CopyCount = 1,
        };
        try
        {
            var baseTicket = queue.UserPrintTicket ?? queue.DefaultPrintTicket;
            return queue.MergeAndValidatePrintTicket(baseTicket, wanted).ValidatedPrintTicket;
        }
        catch (Exception e) when (e is PrintSystemException or InvalidOperationException)
        {
            return wanted;
        }
    }

    public static async Task<PrintOutcome> PrintAsync(IReadOnlyList<PageSource> pages, string printerName, bool showDialog, string jobName)
    {
        var queue = FindQueue(printerName);
        if (queue is null) return PrintOutcome.PrinterMissing;
        var ticket = BuildTicket(queue);

        if (showDialog)
        {
            var dialog = new PrintDialog
            {
                PrintQueue = queue,
                PrintTicket = ticket,
                UserPageRangeEnabled = false,
                CurrentPageEnabled = false,
                SelectedPagesEnabled = false,
            };
            if (dialog.ShowDialog() != true) return PrintOutcome.Cancelled;
            queue = dialog.PrintQueue;
            ticket = dialog.PrintTicket;
        }

        try
        {
            queue.CurrentJobSettings.Description = jobName;
            var writer = PrintQueue.CreateXpsDocumentWriter(queue);
            var finished = new TaskCompletionSource<PrintOutcome>();
            writer.WritingCompleted += (_, e) => finished.TrySetResult(
                e.Cancelled ? PrintOutcome.Cancelled : e.Error is not null ? PrintOutcome.Failed : PrintOutcome.Printed);
            writer.WriteAsync(new SidePaginator(pages), ticket);
            return await finished.Task;
        }
        catch (Exception e) when (e is PrintSystemException or InvalidOperationException or IOException)
        {
            return PrintOutcome.Failed;
        }
    }

    /// <summary>Saves pages as a PDF (each page as a 200 dpi image).</summary>
    public static void SavePdf(IReadOnlyList<PageSource> pages, string path)
    {
        const double dpi = 200;
        var pdfPages = new List<PdfImagePage>();
        foreach (var page in pages)
        {
            double widthPt = page.Size.Width * 72 / 96, heightPt = page.Size.Height * 72 / 96;
            if (page is BlankPageSource)
            {
                pdfPages.Add(new PdfImagePage(null, 0, 0, widthPt, heightPt));
                continue;
            }
            var bitmap = new FormatConvertedBitmap(page.RenderBitmap(dpi), PixelFormats.Bgr24, null, 0);
            var encoder = new JpegBitmapEncoder { QualityLevel = 90 };
            encoder.Frames.Add(BitmapFrame.Create(bitmap));
            using var jpeg = new MemoryStream();
            encoder.Save(jpeg);
            pdfPages.Add(new PdfImagePage(jpeg.ToArray(), bitmap.PixelWidth, bitmap.PixelHeight, widthPt, heightPt));
        }
        using var file = File.Create(path);
        ImagePdfWriter.Write(file, pdfPages);
    }

    /// <summary>Hands pages to the print system one at a time.</summary>
    private sealed class SidePaginator(IReadOnlyList<PageSource> pages) : DocumentPaginator
    {
        public override DocumentPage GetPage(int pageNumber)
        {
            var page = pages[pageNumber];
            var rect = new Rect(page.Size);
            return new DocumentPage(page.CreatePrintVisual(), page.Size, rect, rect);
        }

        public override bool IsPageCountValid => true;
        public override int PageCount => pages.Count;
        public override Size PageSize { get; set; } = PageSource.A4;
        public override IDocumentPaginatorSource Source => null!;
    }
}
