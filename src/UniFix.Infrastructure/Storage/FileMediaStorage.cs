using System.Security.Cryptography;
using Microsoft.Extensions.Options;
using UniFix.Application.Abstractions;

namespace UniFix.Infrastructure.Storage;

public sealed class MediaStorageOptions
{
    public string RootPath { get; set; } = "media";
}

/// <summary>
/// Content-addressed local disk storage: files are sharded by the first two bytes of
/// their SHA-256 hash. Adequate for the pilot; swap for S3/MinIO behind the same
/// interface when media volume grows.
/// </summary>
public sealed class FileMediaStorage : IMediaStorage
{
    private readonly MediaStorageOptions _options;

    public FileMediaStorage(IOptions<MediaStorageOptions> options) => _options = options.Value;

    private string Root => Path.IsPathRooted(_options.RootPath)
        ? _options.RootPath
        : Path.Combine(AppContext.BaseDirectory, _options.RootPath);

    public async Task<StoredMedia> SaveAsync(Stream content, string contentType, string keyPrefix, CancellationToken ct)
    {
        await using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var bytes = buffer.ToArray();

        var hash = SHA256.HashData(bytes);
        var now = DateTime.UtcNow;
        // Tenant-scoped, date-sharded keys mirror the documented S3 layout. The file name
        // is server-generated so a client cannot influence the path.
        var storageKey = $"{keyPrefix}/{now:yyyy}/{now:MM}/{Guid.NewGuid():N}{ExtensionFor(contentType)}";

        var fullPath = Path.Combine(Root, storageKey.Replace('/', Path.DirectorySeparatorChar));
        Directory.CreateDirectory(Path.GetDirectoryName(fullPath)!);
        await File.WriteAllBytesAsync(fullPath, bytes, ct);

        return new StoredMedia(storageKey, contentType, bytes.Length, hash);
    }

    public Task<(Stream Content, string ContentType)?> OpenAsync(string storageKey, CancellationToken ct)
    {
        var fullPath = Path.Combine(Root, storageKey.Replace('/', Path.DirectorySeparatorChar));
        if (!File.Exists(fullPath))
            return Task.FromResult<(Stream, string)?>(null);

        var contentType = Path.GetExtension(fullPath).ToLowerInvariant() switch
        {
            ".png" => "image/png",
            ".webp" => "image/webp",
            ".heic" => "image/heic",
            ".heif" => "image/heif",
            _ => "image/jpeg"
        };

        Stream stream = File.OpenRead(fullPath);
        return Task.FromResult<(Stream, string)?>((stream, contentType));
    }

    private static string ExtensionFor(string contentType) => contentType.ToLowerInvariant() switch
    {
        "image/png" => ".png",
        "image/webp" => ".webp",
        _ => ".jpg"
    };
}
