using System.Security.Cryptography;
using Npgsql;
using NpgsqlTypes;
using UniFix.Application.Abstractions;

namespace UniFix.Infrastructure.Storage;

/// <summary>
/// Postgres-backed media storage. Processed image bytes are kept in
/// <c>media_content</c> instead of relying on a persistent container filesystem.
/// </summary>
public sealed class DbMediaStorage : IMediaStorage
{
    private readonly NpgsqlDataSource _dataSource;

    public DbMediaStorage(NpgsqlDataSource dataSource) => _dataSource = dataSource;

    public async Task<StoredMedia> SaveAsync(
        Stream content,
        string contentType,
        string keyPrefix,
        CancellationToken ct)
    {
        await using var buffer = new MemoryStream();
        await content.CopyToAsync(buffer, ct);
        var bytes = buffer.ToArray();
        if (bytes.Length == 0)
            throw new ArgumentException("Image content cannot be empty.", nameof(content));

        var normalizedContentType = contentType.Trim().ToLowerInvariant();
        var now = DateTime.UtcNow;
        var prefix = keyPrefix.Trim().Trim('/');
        var storageKey =
            $"{prefix}/{now:yyyy}/{now:MM}/{Guid.NewGuid():N}{ExtensionFor(normalizedContentType)}";

        var hash = SHA256.HashData(bytes);

        await using var connection = await _dataSource.OpenConnectionAsync(ct);
        await using var command = new NpgsqlCommand(
            """
            insert into media_content (storage_key, content, content_type, created_at)
            values (@storageKey, @content, @contentType, @createdAt)
            """,
            connection);
        command.Parameters.AddWithValue("storageKey", storageKey);
        var contentParameter = command.Parameters.Add("content", NpgsqlDbType.Bytea);
        contentParameter.Value = bytes;
        command.Parameters.AddWithValue("contentType", normalizedContentType);
        command.Parameters.AddWithValue("createdAt", now);
        await command.ExecuteNonQueryAsync(ct);

        return new StoredMedia(storageKey, normalizedContentType, bytes.Length, hash);
    }

    public async Task<(Stream Content, string ContentType)?> OpenAsync(
        string storageKey,
        CancellationToken ct)
    {
        await using var connection = await _dataSource.OpenConnectionAsync(ct);
        await using var command = new NpgsqlCommand(
            """
            select content, content_type
            from media_content
            where storage_key = @storageKey
            """,
            connection);
        command.Parameters.AddWithValue("storageKey", storageKey);

        await using var reader = await command.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct)) return null;

        var bytes = reader.GetFieldValue<byte[]>(0);
        var contentType = reader.GetString(1);
        Stream stream = new MemoryStream(bytes, writable: false);
        return (stream, contentType);
    }

    private static string ExtensionFor(string contentType) => contentType.ToLowerInvariant() switch
    {
        "image/png" => ".png",
        "image/webp" => ".webp",
        _ => ".jpg",
    };
}
