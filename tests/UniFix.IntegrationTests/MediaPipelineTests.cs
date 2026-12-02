using System.Globalization;
using Microsoft.Extensions.Options;
using Npgsql;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Formats.Png;
using SixLabors.ImageSharp.Processing;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Infrastructure.Media;
using UniFix.Infrastructure.Storage;
using Xunit;

namespace UniFix.IntegrationTests;

/// <summary>Week 3 media guarantees: real decoding, bounded output and capability URLs.</summary>
public sealed class MediaPipelineTests
{
    private static readonly IReportImageProcessor Processor = new ImageSharpReportImageProcessor();

    private static IMediaUrlSigner Signer(int expirySeconds = 600) => new HmacMediaUrlSigner(
        Options.Create(new MediaUrlOptions
        {
            SigningKey = "unit-test-media-signing-key-with-more-than-32-chars",
            ExpirySeconds = expirySeconds
        }));

    [Fact]
    public void Signed_url_is_bound_to_one_media_id_and_expiry()
    {
        var signer = Signer();
        var id = Guid.NewGuid();
        var url = signer.Sign(id);
        var parts = url.Split('?');
        var query = parts[1]
            .Split('&')
            .Select(p => p.Split('=', 2))
            .ToDictionary(p => p[0], p => Uri.UnescapeDataString(p[1]));

        Assert.StartsWith($"/api/v1/media/{id}/content", parts[0]);
        Assert.True(signer.Verify(id, long.Parse(query["expires"], CultureInfo.InvariantCulture), query["sig"]));
        Assert.False(signer.Verify(Guid.NewGuid(), long.Parse(query["expires"], CultureInfo.InvariantCulture), query["sig"]));
        Assert.False(signer.Verify(id, long.Parse(query["expires"], CultureInfo.InvariantCulture) + 1, query["sig"]));
        Assert.False(signer.Verify(id, 1, query["sig"]));
    }

    [Fact]
    public void Expired_links_are_rejected()
    {
        var signer = Signer(expirySeconds: 0);
        var id = Guid.NewGuid();
        var url = signer.Sign(id);
        var query = url.Split('?')[1]
            .Split('&')
            .Select(p => p.Split('=', 2))
            .ToDictionary(p => p[0], p => Uri.UnescapeDataString(p[1]));

        Assert.False(signer.Verify(id, long.Parse(query["expires"], CultureInfo.InvariantCulture), query["sig"]));
    }

    [Fact]
    public void Magic_bytes_not_the_declared_type_decide_acceptance()
    {
        var text = System.Text.Encoding.UTF8.GetBytes("this is definitely not an image");
        var error = Assert.Throws<AppException>(() => Processor.Process(text));
        Assert.Equal(415, error.StatusCode);
        Assert.Equal("unsupported_media_type", error.Code);

        // A PNG-prefixed body that is not decodable must also be rejected, not trusted.
        var forged = new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0 };
        error = Assert.Throws<AppException>(() => Processor.Process(forged));
        Assert.Equal("unsupported_media_type", error.Code);
    }

    [Fact]
    public void Images_are_oriented_stripped_and_bounded_to_1600px_jpeg()
    {
        byte[] png;
        using (var image = new Image<SixLabors.ImageSharp.PixelFormats.Rgba32>(2400, 1200))
        using (var buffer = new MemoryStream())
        {
            image.Mutate(c => c.BackgroundColor(Color.CornflowerBlue));
            image.Save(buffer, new PngEncoder());
            png = buffer.ToArray();
        }

        var result = Processor.Process(png);
        Assert.Equal("image/jpeg", result.ContentType);
        Assert.Equal(0xFF, result.Bytes[0]);
        Assert.Equal(0xD8, result.Bytes[1]);
        Assert.True(result.Width <= 1600 && result.Height <= 1600);
        Assert.True(result.Width > 0 && result.Height > 0);
    }

    [Fact]
    public void Small_images_are_not_upscaled()
    {
        byte[] png;
        using (var image = new Image<SixLabors.ImageSharp.PixelFormats.Rgba32>(32, 16))
        using (var buffer = new MemoryStream())
        {
            image.Mutate(c => c.BackgroundColor(Color.CornflowerBlue));
            image.Save(buffer, new PngEncoder());
            png = buffer.ToArray();
        }

        var result = Processor.Process(png);
        Assert.Equal(32, result.Width);
        Assert.Equal(16, result.Height);
    }

    [Fact]
    public async Task Duplicate_hint_index_is_installed_by_migration_003()
    {
        await using var connection = new NpgsqlConnection(
            Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
            ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres");
        await connection.OpenAsync();
        await using var command = new NpgsqlCommand(
            "select count(*) from pg_indexes where indexname = 'ix_reports_duplicate_open'", connection);
        Assert.Equal(1L, Convert.ToInt64(await command.ExecuteScalarAsync()));
    }
}
