using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;

namespace DuplexHelper.Documents;

/// <summary>
/// Converts Office and other documents to PDF using Microsoft Office (if installed)
/// or LibreOffice (if installed). Nothing is downloaded.
/// </summary>
public static class OfficeConverter
{
    private static readonly string[] WordExtensions = [".doc", ".docx", ".odt", ".html", ".htm"];
    private static readonly string[] ExcelExtensions = [".xls", ".xlsx", ".ods"];
    private static readonly string[] PowerPointExtensions = [".ppt", ".pptx", ".odp"];

    /// <summary>Where LibreOffice's command-line program is, or null.</summary>
    public static string? LibreOfficePath
    {
        get
        {
            string[] roots =
            [
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),
            ];
            return roots.Where(r => !string.IsNullOrEmpty(r))
                .Select(r => Path.Combine(r, "LibreOffice", "program", "soffice.exe"))
                .FirstOrDefault(File.Exists);
        }
    }

    private static bool HasOfficeApp(string progId) => Type.GetTypeFromProgID(progId) is not null;

    /// <summary>Where conversions go. Cleared when the app starts.</summary>
    public static string TempRoot => Path.Combine(Path.GetTempPath(), "DuplexHelper");

    public static async Task<string> ToPdfAsync(string path)
    {
        var name = Path.GetFileName(path);
        var ext = Path.GetExtension(path).ToLowerInvariant();
        var outDir = Path.Combine(TempRoot, Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(outDir);
        var output = Path.Combine(outDir, Path.GetFileNameWithoutExtension(path) + ".pdf");
        var fullPath = Path.GetFullPath(path);

        (string progId, Action<string, string> convert)? office =
            WordExtensions.Contains(ext) ? ("Word.Application", WordToPdf)
            : ExcelExtensions.Contains(ext) ? ("Excel.Application", ExcelToPdf)
            : PowerPointExtensions.Contains(ext) ? ("PowerPoint.Application", PowerPointToPdf)
            : null;

        string? officeError = null;
        if (office is { } o && HasOfficeApp(o.progId))
        {
            try
            {
                await RunOnStaThread(() => o.convert(fullPath, output));
                if (File.Exists(output)) return output;
            }
            catch (Exception e)
            {
                officeError = e.Message;
            }
        }

        if (LibreOfficePath is { } soffice)
        {
            var converted = await LibreOfficeToPdfAsync(soffice, fullPath, outDir);
            if (converted is not null) return converted;
            throw new DocumentException(
                $"LibreOffice couldn't convert “{name}”. Open it in LibreOffice, choose File > Export as PDF, and add the PDF instead.");
        }

        if (officeError is not null)
            throw new DocumentException(
                $"Microsoft Office couldn't convert “{name}”. If it has a password, open it, save a copy without one, and try again.");

        var app = office?.progId switch
        {
            "Excel.Application" => "Microsoft Excel",
            "PowerPoint.Application" => "Microsoft PowerPoint",
            "Word.Application" => "Microsoft Word",
            _ => null,
        };
        throw new DocumentException(app is null
            ? $"Duplex Helper can't open “{name}”. Save it as a PDF first, or install LibreOffice to open more kinds of file."
            : $"Opening “{name}” needs {app} or LibreOffice. Install one of them, or save the file as a PDF first.");
    }

    private static Task RunOnStaThread(Action action)
    {
        var done = new TaskCompletionSource();
        var thread = new Thread(() =>
        {
            try { action(); done.SetResult(); }
            catch (Exception e) { done.SetException(e); }
        });
        thread.SetApartmentState(ApartmentState.STA);
        thread.IsBackground = true;
        thread.Start();
        return done.Task;
    }

    // A password that is never right: protected files then fail instead of waiting for a hidden prompt.
    private const string NoPassword = "\u0001";

    private static void WordToPdf(string input, string output)
    {
        dynamic? app = null, document = null;
        try
        {
            app = Activator.CreateInstance(Type.GetTypeFromProgID("Word.Application")!)!;
            app.Visible = false;
            app.DisplayAlerts = 0;
            // FileName, ConfirmConversions, ReadOnly, AddToRecentFiles, PasswordDocument
            document = app.Documents.Open(input, false, true, false, NoPassword);
            document.ExportAsFixedFormat(output, 17); // wdExportFormatPDF
        }
        finally
        {
            try { document?.Close(0); } catch (COMException) { }
            try { app?.Quit(0); } catch (COMException) { }
            Release(document);
            Release(app);
        }
    }

    private static void ExcelToPdf(string input, string output)
    {
        dynamic? app = null, workbook = null;
        try
        {
            app = Activator.CreateInstance(Type.GetTypeFromProgID("Excel.Application")!)!;
            app.Visible = false;
            app.DisplayAlerts = false;
            // Filename, UpdateLinks, ReadOnly, Format, Password
            workbook = app.Workbooks.Open(input, 0, true, Missing.Value, NoPassword);
            workbook.ExportAsFixedFormat(0, output); // xlTypePDF
        }
        finally
        {
            try { workbook?.Close(false); } catch (COMException) { }
            try { app?.Quit(); } catch (COMException) { }
            Release(workbook);
            Release(app);
        }
    }

    private static void PowerPointToPdf(string input, string output)
    {
        dynamic? app = null, presentation = null;
        try
        {
            app = Activator.CreateInstance(Type.GetTypeFromProgID("PowerPoint.Application")!)!;
            // FileName, ReadOnly (msoTrue), Untitled (msoFalse), WithWindow (msoFalse)
            presentation = app.Presentations.Open(input, -1, 0, 0);
            presentation.SaveAs(output, 32); // ppSaveAsPDF
        }
        finally
        {
            try { presentation?.Close(); } catch (COMException) { }
            try { app?.Quit(); } catch (COMException) { }
            Release(presentation);
            Release(app);
        }
    }

    private static void Release(object? comObject)
    {
        if (comObject is not null && Marshal.IsComObject(comObject))
            Marshal.FinalReleaseComObject(comObject);
    }

    private static async Task<string?> LibreOfficeToPdfAsync(string soffice, string input, string outDir)
    {
        var profile = new Uri(Path.Combine(outDir, "profile") + Path.DirectorySeparatorChar).AbsoluteUri;
        var start = new ProcessStartInfo(soffice)
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            ArgumentList =
            {
                $"-env:UserInstallation={profile}",
                "--headless", "--norestore", "--nolockcheck",
                "--convert-to", "pdf",
                "--outdir", outDir,
                input,
            },
        };
        try
        {
            using var process = Process.Start(start);
            if (process is null) return null;
            using var timeout = new CancellationTokenSource(TimeSpan.FromMinutes(3));
            try
            {
                await process.WaitForExitAsync(timeout.Token);
            }
            catch (OperationCanceledException)
            {
                process.Kill(entireProcessTree: true);
                return null;
            }
            if (process.ExitCode != 0) return null;
        }
        catch (System.ComponentModel.Win32Exception)
        {
            return null;
        }
        return Directory.EnumerateFiles(outDir, "*.pdf").FirstOrDefault();
    }
}
