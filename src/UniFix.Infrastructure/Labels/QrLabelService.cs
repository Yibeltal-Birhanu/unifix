using QRCoder;
using QuestPDF;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;
using UniFix.Application.Abstractions;

namespace UniFix.Infrastructure.Labels;

/// <summary>
/// Renders a single A6 landscape door label: wordmark, university, room name/code,
/// a scannable QR pointing at the public /f/{token} URL, and the short support code.
/// The token is only ever present in the generated QR image; the API never returns it
/// after creation.
/// </summary>
public sealed class QrLabelService : IQrLabelService
{
    private const string Teal = "#0F766E";
    private const string Ink = "#111827";
    private const string Muted = "#6B7280";

    private const string WordmarkSvg =
        "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 32 32\" width=\"32\" height=\"32\">" +
        "<rect width=\"32\" height=\"32\" rx=\"8\" fill=\"#0F766E\" />" +
        "<path d=\"M9 16.5l4.2 4.2L23 11\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"3\" " +
        "stroke-linecap=\"round\" stroke-linejoin=\"round\" /></svg>";

    static QrLabelService() => Settings.License = LicenseType.Community;

    public byte[] Create(QrLabelData data)
    {
        var scanUrl = $"{data.PublicBaseUrl.TrimEnd('/')}/f/{data.Token}";
        byte[] qrPng;
        using (var generator = new QRCodeGenerator())
        using (var payload = generator.CreateQrCode(scanUrl, QRCodeGenerator.ECCLevel.Q))
        {
            qrPng = new PngByteQRCode(payload).GetGraphic(
                12,
                new byte[] { 15, 118, 110 },
                new byte[] { 255, 255, 255 },
                true);
        }

        return Document.Create(container =>
        {
            container.Page(page =>
            {
                page.Size(PageSizes.A6.Landscape());
                page.Margin(14, Unit.Point);
                page.DefaultTextStyle(style => style.FontSize(10).FontColor(Ink));

                page.Header().Row(row =>
                {
                    row.ConstantItem(24).Svg(WordmarkSvg);
                    row.ConstantItem(4);
                    row.AutoItem().Text("UniFix").FontSize(14).Bold().FontColor(Teal);
                    row.RelativeItem().AlignRight().Text(data.UniversityName)
                        .FontSize(9).FontColor(Muted);
                });

                page.Content().Column(column =>
                {
                    column.Item().PaddingTop(10).Text(data.LocationName)
                        .FontSize(23).Bold().FontColor(Ink);
                    column.Item().PaddingTop(2).Text($"{data.BuildingName}  ·  Room code {data.LocationCode}")
                        .FontSize(11).FontColor(Muted);

                    column.Item().PaddingTop(8).AlignCenter().Width(126).Image(qrPng).FitWidth();
                    column.Item().PaddingTop(4).AlignCenter().Text("SCAN TO REPORT A PROBLEM")
                        .FontSize(8).FontColor(Muted);
                    column.Item().AlignCenter().Text($"Short code: {data.Token[^5..]}")
                        .FontSize(11).Bold().FontColor(Teal);
                });

                page.Footer().AlignCenter().Text("Printed by UniFix · scan, or enter the short code in the app")
                    .FontSize(7).FontColor(Muted);
            });
        }).GeneratePdf();
    }
}
