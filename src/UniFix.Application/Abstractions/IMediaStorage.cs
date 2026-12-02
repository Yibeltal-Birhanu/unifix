namespace UniFix.Application.Abstractions;

public sealed record StoredMedia(string StorageKey, string ContentType, int ByteSize, byte[] Sha256);

public interface IMediaStorage
{
    /// <summary>
    /// Stores processed bytes under a tenant-scoped key built from <paramref name="keyPrefix"/>.
    /// The caller supplies only validated, re-encoded image bytes.
    /// </summary>
    Task<StoredMedia> SaveAsync(Stream content, string contentType, string keyPrefix, CancellationToken ct);
    Task<(Stream Content, string ContentType)?> OpenAsync(string storageKey, CancellationToken ct);
}

public interface IClock
{
    DateTime UtcNow { get; }
}

public sealed class SystemClock : IClock
{
    public DateTime UtcNow => DateTime.UtcNow;
}
