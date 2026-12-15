using System.Text;
using System.Text.RegularExpressions;
using DuplexHelper.Core;

namespace DuplexHelper.Core.Tests;

[TestClass]
public sealed class PrinterChooserTests
{
    [TestMethod]
    public void RememberedPrinterWins() =>
        Assert.AreEqual("Office Laser",
            PrinterChooser.Choose("Office Laser", ["Canon G3020 series", "Office Laser"], "Canon G3020 series"));

    [TestMethod]
    public void PicksG3020WhenNothingRemembered() =>
        Assert.AreEqual("Canon G3020 series",
            PrinterChooser.Choose("", ["Office Laser", "Canon G3020 series"], "Office Laser"));

    [TestMethod]
    public void RecognisesG30x0Models()
    {
        Assert.IsTrue(PrinterChooser.IsCanonG30x0("Canon G3010 series"));
        Assert.IsTrue(PrinterChooser.IsCanonG30x0("canon g3060"));
        Assert.IsFalse(PrinterChooser.IsCanonG30x0("Canon G6020"));
        Assert.IsFalse(PrinterChooser.IsCanonG30x0("HP LaserJet"));
    }

    [TestMethod]
    public void ForgottenPrinterFallsBackToDefault() =>
        Assert.AreEqual("Home Inkjet",
            PrinterChooser.Choose("Old Printer", ["Office Laser", "Home Inkjet"], "Home Inkjet"));

    [TestMethod]
    public void FallsBackToFirstPrinter() =>
        Assert.AreEqual("A", PrinterChooser.Choose(null, ["A", "B"], null));

    [TestMethod]
    public void NoPrinters() =>
        Assert.IsNull(PrinterChooser.Choose("Canon G3020", [], null));
}

[TestClass]
public sealed class AppSettingsTests
{
    [TestMethod]
    public void DefaultsAndPersistence()
    {
        var path = Path.Combine(Path.GetTempPath(), $"duplex-{Guid.NewGuid()}", "settings.json");
        try
        {
            var settings = AppSettings.Load(path);
            Assert.IsTrue(settings.AddBlankBack);
            Assert.IsFalse(settings.ReverseSide2);
            Assert.IsFalse(settings.Side2TopsUp);
            Assert.IsTrue(settings.ShowPrintDialog);

            settings.ReverseSide2 = true;
            settings.PrinterName = "Canon G3020 series";
            settings.Save(path);

            var again = AppSettings.Load(path);
            Assert.IsTrue(again.ReverseSide2);
            Assert.AreEqual("Canon G3020 series", again.PrinterName);
        }
        finally
        {
            Directory.Delete(Path.GetDirectoryName(path)!, recursive: true);
        }
    }

    [TestMethod]
    public void DamagedFileGivesDefaults()
    {
        var path = Path.GetTempFileName();
        File.WriteAllText(path, "{ not json");
        try
        {
            Assert.IsTrue(AppSettings.Load(path).AddBlankBack);
        }
        finally
        {
            File.Delete(path);
        }
    }
}

[TestClass]
public sealed class ImagePdfWriterTests
{
    [TestMethod]
    public void WritesOnePagePerEntryWithValidXref()
    {
        // Smallest possible JPEG-like payload; the writer does not decode it.
        var fakeJpeg = new byte[] { 0xFF, 0xD8, 0xFF, 0xD9 };
        var pages = new[]
        {
            new PdfImagePage(fakeJpeg, 10, 14, ImagePdfWriter.A4WidthPoints, ImagePdfWriter.A4HeightPoints),
            new PdfImagePage(null, 0, 0, ImagePdfWriter.A4WidthPoints, ImagePdfWriter.A4HeightPoints),
        };
        using var stream = new MemoryStream();
        ImagePdfWriter.Write(stream, pages);
        var bytes = stream.ToArray();
        var text = Encoding.Latin1.GetString(bytes);

        StringAssert.StartsWith(text, "%PDF-1.4");
        Assert.AreEqual(2, Regex.Matches(text, @"/Type /Page ").Count);
        StringAssert.Contains(text, "/Count 2");
        StringAssert.Contains(text, "/MediaBox [0 0 595.276 841.89]");

        // Every xref offset must point at "N 0 obj".
        int startxref = int.Parse(Regex.Match(text, @"startxref\n(\d+)").Groups[1].Value);
        StringAssert.StartsWith(text[startxref..], "xref");
        var offsets = Regex.Matches(text[startxref..], @"(\d{10}) 00000 n").Select(m => int.Parse(m.Groups[1].Value)).ToList();
        Assert.AreEqual(2 + 3 * pages.Length, offsets.Count);
        for (int i = 0; i < offsets.Count; i++)
            StringAssert.StartsWith(text[offsets[i]..], $"{i + 1} 0 obj");
    }
}
