using System.Globalization;
using System.Text;

namespace DuplexHelper.Core;

/// <summary>One page for <see cref="ImagePdfWriter"/>: a JPEG filling the page, or blank.</summary>
/// <param name="Jpeg">JPEG bytes, or null for a blank page.</param>
/// <param name="PixelWidth">Width of the JPEG in pixels.</param>
/// <param name="PixelHeight">Height of the JPEG in pixels.</param>
/// <param name="WidthPoints">Page width in PDF points (1/72 inch).</param>
/// <param name="HeightPoints">Page height in PDF points.</param>
public sealed record PdfImagePage(byte[]? Jpeg, int PixelWidth, int PixelHeight, double WidthPoints, double HeightPoints);

/// <summary>Writes a simple PDF where each page is one full-page JPEG. Used for "Save side PDF".</summary>
public static class ImagePdfWriter
{
    /// <summary>A4 in PDF points.</summary>
    public const double A4WidthPoints = 595.276;
    public const double A4HeightPoints = 841.89;

    public static void Write(Stream output, IReadOnlyList<PdfImagePage> pages)
    {
        var offsets = new List<long>();
        long position = 0;

        void Raw(byte[] bytes) { output.Write(bytes); position += bytes.Length; }
        void Text(string s) => Raw(Encoding.ASCII.GetBytes(s));
        string N(double v) => v.ToString("0.###", CultureInfo.InvariantCulture);

        // Object numbers: 1 catalog, 2 page tree, then 3 per page (page, content, image).
        int PageObj(int i) => 3 + i * 3;

        Text("%PDF-1.4\n");
        Raw([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]); // binary marker comment

        void Begin(int number) { offsets.Add(position); Text($"{number} 0 obj\n"); }
        void End() => Text("endobj\n");

        Begin(1);
        Text("<< /Type /Catalog /Pages 2 0 R >>\n");
        End();

        Begin(2);
        var kids = string.Join(" ", Enumerable.Range(0, pages.Count).Select(i => $"{PageObj(i)} 0 R"));
        Text($"<< /Type /Pages /Kids [{kids}] /Count {pages.Count} >>\n");
        End();

        for (int i = 0; i < pages.Count; i++)
        {
            var page = pages[i];
            int pageObj = PageObj(i), contentObj = pageObj + 1, imageObj = pageObj + 2;
            string w = N(page.WidthPoints), h = N(page.HeightPoints);

            Begin(pageObj);
            string resources = page.Jpeg is null ? "<< >>" : $"<< /XObject << /Im0 {imageObj} 0 R >> >>";
            Text($"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {w} {h}] /Resources {resources} /Contents {contentObj} 0 R >>\n");
            End();

            var content = page.Jpeg is null ? "" : $"q {w} 0 0 {h} 0 0 cm /Im0 Do Q";
            Begin(contentObj);
            Text($"<< /Length {content.Length} >>\nstream\n{content}\nendstream\n");
            End();

            // Always write the image object so numbering stays regular; blank pages get a 1×1 white pixel.
            Begin(imageObj);
            if (page.Jpeg is not null)
            {
                Text($"<< /Type /XObject /Subtype /Image /Width {page.PixelWidth} /Height {page.PixelHeight} " +
                     $"/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length {page.Jpeg.Length} >>\nstream\n");
                Raw(page.Jpeg);
                Text("\nendstream\n");
            }
            else
            {
                Text("<< /Type /XObject /Subtype /Image /Width 1 /Height 1 /ColorSpace /DeviceGray /BitsPerComponent 8 /Length 1 >>\nstream\n");
                Raw([0xFF]);
                Text("\nendstream\n");
            }
            End();
        }

        long xref = position;
        Text($"xref\n0 {offsets.Count + 1}\n0000000000 65535 f \n");
        foreach (var offset in offsets) Text($"{offset:D10} 00000 n \n");
        Text($"trailer\n<< /Size {offsets.Count + 1} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n");
    }
}
