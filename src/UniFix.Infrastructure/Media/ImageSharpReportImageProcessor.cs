using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Formats.Jpeg;
using SixLabors.ImageSharp.Processing;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;

namespace UniFix.Infrastructure.Media;

/// <summary>
/// Week 3 image pipeline: magic-byte sniff → pixel limit → decode → EXIF strip and
/// auto-orient → longest edge 1600 px → JPEG q82. The declared Content-Type is ignored.
/// </summary>
public sealed class ImageSharpReportImageProcessor : IReportImageProcessor
{
    private const int MaxEdge = 1600;
    private const long MaxPixels = 40_000_000;

    public ProcessedReportImage Process(byte[] bytes)
    {
        var format = Sniff(bytes)
            ?? throw new AppException(415, "unsupported_media_type",
                "Only JPEG, PNG and WEBP images are accepted.");

        try
        {
            var info = Image.Identify(bytes);
            if ((long)info.Width * info.Height > MaxPixels)
                throw new AppException(413, "upload_too_large",
                    "The image resolution is too high (maximum 40 megapixels).");

            using var image = Image.Load(bytes);

            // Loading discards EXIF/GPS metadata; AutoOrient applies the orientation tag
            // before it is discarded so the stored pixels are already upright.
            image.Mutate(context => context.AutoOrient());

            // Only downscale. ImageSharp 4's Max mode will enlarge a small image to fill
            // the box, which wastes space and changes a thumbnail's apparent quality.
            if (Math.Max(image.Width, image.Height) > MaxEdge)
            {
                image.Mutate(context => context.Resize(new ResizeOptions
                {
                    Size = new Size(MaxEdge, MaxEdge),
                    Mode = ResizeMode.Max
                }));
            }

            using var output = new MemoryStream();
            image.Save(output, new JpegEncoder { Quality = 82 });
            return new ProcessedReportImage(output.ToArray(), "image/jpeg", image.Width, image.Height);
        }
        catch (AppException)
        {
            throw;
        }
        catch (Exception)
        {
            throw new AppException(415, "unsupported_media_type",
                "The image could not be read. Use a valid JPEG, PNG or WEBP file.");
        }
    }

    /// <returns>image/jpeg, image/png or image/webp — based on bytes, not the client.</returns>
    private static string? Sniff(byte[] bytes)
    {
        if (bytes.Length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF)
            return "image/jpeg";

        if (bytes.Length >= 8 &&
            bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 &&
            bytes[4] == 0x0D && bytes[5] == 0x0A && bytes[6] == 0x1A && bytes[7] == 0x0A)
            return "image/png";

        if (bytes.Length >= 12 &&
            bytes[0] == (byte)'R' && bytes[1] == (byte)'I' && bytes[2] == (byte)'F' && bytes[3] == (byte)'F' &&
            bytes[8] == (byte)'W' && bytes[9] == (byte)'E' && bytes[10] == (byte)'B' && bytes[11] == (byte)'P')
            return "image/webp";

        return null;
    }
}
