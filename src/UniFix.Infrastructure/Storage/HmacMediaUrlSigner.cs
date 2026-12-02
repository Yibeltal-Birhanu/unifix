using System.Security.Cryptography;
using System.Text;
using Microsoft.Extensions.Options;
using UniFix.Application.Abstractions;

namespace UniFix.Infrastructure.Storage;

/// <summary>
/// HMAC-signed, 10-minute media URLs. The signature binds the media id and expiry, so a
/// token cannot be swapped for another photo or replayed after it expires.
/// </summary>
public sealed class HmacMediaUrlSigner : IMediaUrlSigner
{
    private readonly MediaUrlOptions _options;
    private readonly byte[] _key;

    public HmacMediaUrlSigner(IOptions<MediaUrlOptions> options)
    {
        _options = options.Value;
        if (string.IsNullOrWhiteSpace(_options.SigningKey) || _options.SigningKey.Length < 32)
            throw new InvalidOperationException("Media:SigningKey must be at least 32 characters.");
        _key = Encoding.UTF8.GetBytes(_options.SigningKey);
        if (_options.ExpirySeconds < 0)
            throw new InvalidOperationException("Media:ExpirySeconds cannot be negative.");
    }

    public string Sign(Guid mediaId)
    {
        var expires = DateTimeOffset.UtcNow.ToUnixTimeSeconds() + _options.ExpirySeconds;
        var signature = Compute(mediaId, expires);
        return $"/api/v1/media/{mediaId}/content?expires={expires}&sig={Uri.EscapeDataString(signature)}";
    }

    public bool Verify(Guid mediaId, long expires, string signature)
    {
        if (expires <= DateTimeOffset.UtcNow.ToUnixTimeSeconds())
            return false;
        if (string.IsNullOrWhiteSpace(signature))
            return false;

        var expected = Compute(mediaId, expires);
        return CryptographicOperations.FixedTimeEquals(
            Encoding.UTF8.GetBytes(expected),
            Encoding.UTF8.GetBytes(signature));
    }

    private string Compute(Guid mediaId, long expires)
    {
        var payload = $"{mediaId}|{expires}";
        var hash = HMACSHA256.HashData(_key, Encoding.UTF8.GetBytes(payload));
        return Convert.ToBase64String(hash)
            .TrimEnd('=')
            .Replace('+', '-')
            .Replace('/', '_');
    }
}
