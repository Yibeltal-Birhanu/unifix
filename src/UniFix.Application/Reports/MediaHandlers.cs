using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Reports;

public sealed class UploadReportImageHandler
{
    private const int MaxBytes = 10 * 1024 * 1024;
    private const int MaxPhotos = 5;

    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaStorage _storage;
    private readonly IReportImageProcessor _images;
    private readonly IMediaUrlSigner _signer;

    public UploadReportImageHandler(
        IUniFixDbContext db,
        ICurrentUser current,
        IMediaStorage storage,
        IReportImageProcessor images,
        IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _storage = storage;
        _images = images;
        _signer = signer;
    }

    public async Task<MediaDto> HandleAsync(
        Guid reportId,
        Stream content,
        string? kind,
        CancellationToken ct)
    {
        var report = await _db.Reports.FirstOrDefaultAsync(r => r.Id == reportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Report not found.");

        if (!ReportRules.CanView(_current, report))
            throw AppException.Forbidden();

        if (report.Status is ReportStatus.Resolved or ReportStatus.Rejected or ReportStatus.Withdrawn)
            throw AppException.Conflict("report_closed", "Photos cannot be added to a closed report.");

        var mediaKind = MediaKind.Problem;
        if (!string.IsNullOrWhiteSpace(kind) &&
            !Enum.TryParse(kind, ignoreCase: true, out mediaKind))
        {
            throw AppException.Validation("kind", $"Unknown media kind '{kind}'.");
        }

        var existingCount = await _db.ReportMedia.CountAsync(m => m.ReportId == reportId, ct);
        if (existingCount >= MaxPhotos)
            throw new AppException(422, "too_many_images", $"A report can have at most {MaxPhotos} photos.");

        await using var buffer = new MemoryStream();
        await CopyWithLimitAsync(content, buffer, MaxBytes, ct);
        if (buffer.Length == 0)
            throw AppException.Validation("file", "The uploaded file is empty.");

        // The processor sniffs magic bytes, ignores the client's Content-Type, strips EXIF,
        // auto-orients and re-encodes. Only its output is written to storage.
        var image = _images.Process(buffer.ToArray());
        await using var output = new MemoryStream(image.Bytes);
        var stored = await _storage.SaveAsync(
            output, image.ContentType, report.UniversityId.ToString(), ct);

        var media = new ReportMedia
        {
            Id = Guid.NewGuid(),
            UniversityId = report.UniversityId,
            ReportId = report.Id,
            UploadedById = _current.UserId,
            Kind = mediaKind,
            StorageKey = stored.StorageKey,
            ContentType = image.ContentType,
            ByteSize = stored.ByteSize,
            Sha256 = stored.Sha256,
            Width = image.Width,
            Height = image.Height,
            CreatedAt = DateTime.UtcNow
        };

        _db.ReportMedia.Add(media);
        await _db.SaveChangesAsync(ct);

        return new MediaDto(
            media.Id,
            media.Kind.ToString(),
            _signer.Sign(media.Id),
            media.ContentType,
            media.ByteSize,
            media.Width,
            media.Height,
            UploadedByMe: true);
    }

    private static async Task CopyWithLimitAsync(Stream source, Stream destination, int maxBytes, CancellationToken ct)
    {
        var total = 0;
        var chunk = new byte[81920];
        while (true)
        {
            var read = await source.ReadAsync(chunk, ct);
            if (read == 0) break;
            total += read;
            if (total > maxBytes)
                throw new AppException(413, "upload_too_large", "Each photo must be 10 MB or smaller.");
            await destination.WriteAsync(chunk.AsMemory(0, read), ct);
        }
    }
}

/// <summary>Authorises a media id before issuing a short-lived signed URL.</summary>
public sealed class GetMediaHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public GetMediaHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public async Task<string> HandleAsync(Guid mediaId, CancellationToken ct)
    {
        var media = await _db.ReportMedia
            .Include(m => m.Report)
            .FirstOrDefaultAsync(m => m.Id == mediaId, ct)
            ?? throw AppException.NotFound("media_not_found", "Photo not found.");

        if (!ReportRules.CanView(_current, media.Report))
            throw AppException.Forbidden();

        return _signer.Sign(media.Id);
    }
}

/// <summary>
/// Serves the bytes for a signed URL. The signature is the capability: no bearer token is
/// required, because it is bound to one media id and expires after 10 minutes.
/// </summary>
public sealed class GetSignedMediaHandler
{
    private readonly IUniFixDbContext _db;
    private readonly IMediaStorage _storage;
    private readonly IMediaUrlSigner _signer;

    public GetSignedMediaHandler(IUniFixDbContext db, IMediaStorage storage, IMediaUrlSigner signer)
    {
        _db = db;
        _storage = storage;
        _signer = signer;
    }

    public async Task<(Stream Content, string ContentType)> HandleAsync(
        Guid mediaId, long expires, string signature, CancellationToken ct)
    {
        if (!_signer.Verify(mediaId, expires, signature))
            throw AppException.Forbidden("This photo link has expired or is invalid.");

        // Query filters depend on the authenticated tenant; a signed link is deliberately
        // tenant-agnostic because the HMAC already caps what it can access.
        var media = await _db.ReportMedia
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(m => m.Id == mediaId, ct)
            ?? throw AppException.NotFound("media_not_found", "Photo not found.");

        return await _storage.OpenAsync(media.StorageKey, ct)
            ?? throw AppException.NotFound("media_missing", "The photo file is no longer available.");
    }
}
