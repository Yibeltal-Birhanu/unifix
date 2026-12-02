using System.Collections.Concurrent;
using System.Security.Cryptography;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Facilities;

public static class Crockford
{
    private const string Alphabet = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";

    public static string Encode(ReadOnlySpan<byte> bytes)
    {
        // 100 bits of entropy rendered as 20 Crockford base32 characters.
        var builder = new System.Text.StringBuilder(20);
        var buffer = 0;
        var bits = 0;
        foreach (var b in bytes)
        {
            buffer = (buffer << 8) | b;
            bits += 8;
            while (bits >= 5 && builder.Length < 20)
            {
                bits -= 5;
                builder.Append(Alphabet[(buffer >> bits) & 0x1F]);
            }
        }

        return builder.ToString();
    }
}

public sealed class GenerateQrHandler
{
    // Serialises rotations for the same location inside one API instance and tracks a
    // monotonic version so a request that arrived before a competing rotation committed
    // loses with a clean 409 instead of issuing a code that is already stale. The partial
    // unique index remains the cross-instance guarantee in a multi-API deployment.
    private static readonly ConcurrentDictionary<Guid, SemaphoreSlim> RotationGates = new();
    private static readonly ConcurrentDictionary<Guid, long> RotationVersions = new();

    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IQrLabelService _labels;
    private readonly AppUrlOptions _urls;

    public GenerateQrHandler(
        IUniFixDbContext db,
        ICurrentUser current,
        IQrLabelService labels,
        IOptions<AppUrlOptions> urls)
    {
        _db = db;
        _current = current;
        _labels = labels;
        _urls = urls.Value;
    }

    public async Task<CreateQrResponse> HandleAsync(Guid locationId, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        // Capture the rotation version at request entry, before any async DB work, so
        // two simultaneous requests observe the same version and only one can win.
        var observedVersion = RotationVersions.GetOrAdd(locationId, _ => 0);

        var location = await _db.Locations
            .Include(l => l.Building)
            .FirstOrDefaultAsync(l => l.Id == locationId, ct)
            ?? throw AppException.NotFound("location_not_found", "Location not found.");

        if (!location.IsActive)
            throw AppException.Conflict("location_inactive", "Cannot generate a code for an inactive location.");

        var universityName = await _db.Universities
            .Where(u => u.Id == location.UniversityId)
            .Select(u => u.Name)
            .FirstOrDefaultAsync(ct) ?? "UniFix";

        var baseUrl = _urls.BaseUrl.TrimEnd('/');

        var gate = RotationGates.GetOrAdd(locationId, _ => new SemaphoreSlim(1, 1));
        await gate.WaitAsync(ct);
        try
        {
            var currentVersion = RotationVersions.GetOrAdd(locationId, _ => 0);
            if (currentVersion != observedVersion)
                throw AppException.Conflict(
                    "qr_rotation_conflict",
                    "Another rotation completed first. Refresh the page and try again.");

            var now = DateTime.UtcNow;

            // Rotation: revoke the current code and insert its replacement in one save.
            var active = await _db.FacilityQrCodes
                .Where(q => q.LocationId == locationId && q.IsActive)
                .ToListAsync(ct);
            foreach (var old in active)
            {
                old.IsActive = false;
                old.RevokedAt = now;
                old.RevokedBy = _current.UserId;
                old.RevokeReason = "Rotated";
            }

            var token = $"UF-{Crockford.Encode(RandomNumberGenerator.GetBytes(13))}";
            var formatted = $"UF-{token[3..8]}-{token[8..13]}-{token[13..18]}-{token[18..23]}";

            var qr = new FacilityQrCode
            {
                Id = Guid.NewGuid(),
                UniversityId = location.UniversityId,
                LocationId = location.Id,
                TokenHash = Hashing.Sha256(formatted),
                TokenHint = formatted[^5..],
                LabelPdf = _labels.Create(new QrLabelData(
                    formatted,
                    location.Name,
                    location.Code,
                    location.Building.Name,
                    universityName,
                    baseUrl)),
                IsActive = true,
                CreatedBy = _current.UserId,
                CreatedAt = now
            };

            _db.FacilityQrCodes.Add(qr);

            try
            {
                await _db.SaveChangesAsync(ct);
            }
            catch (DbUpdateException)
            {
                // ux_qr_one_active_per_location or ux_qr_token_hash lost the race
                // in a multi-instance deployment.
                throw AppException.Conflict(
                    "qr_rotation_conflict",
                    "Another rotation completed first. Refresh the page and try again.");
            }

            RotationVersions.AddOrUpdate(locationId, 1, (_, version) => version + 1);
            return new CreateQrResponse(formatted, $"{baseUrl}/f/{formatted}", qr.Id);
        }
        finally
        {
            gate.Release();
        }
    }
}

public sealed class RevokeQrHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public RevokeQrHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task HandleAsync(Guid locationId, string? reason, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var active = await _db.FacilityQrCodes
            .Where(q => q.LocationId == locationId && q.IsActive)
            .ToListAsync(ct);

        if (active.Count == 0)
            throw AppException.NotFound("qr_not_found", "This location has no active QR code.");

        var now = DateTime.UtcNow;
        foreach (var qr in active)
        {
            qr.IsActive = false;
            qr.RevokedAt = now;
            qr.RevokedBy = _current.UserId;
            qr.RevokeReason = reason ?? "Revoked by admin";
        }

        await _db.SaveChangesAsync(ct);
    }
}

public sealed class GetQrLabelHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetQrLabelHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<(byte[] Pdf, string FileName)> HandleAsync(Guid locationId, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var qr = await _db.FacilityQrCodes
            .Where(q => q.LocationId == locationId)
            .OrderByDescending(q => q.CreatedAt)
            .FirstOrDefaultAsync(ct)
            ?? throw AppException.NotFound("qr_not_found", "This location has no QR label.");

        if (qr.LabelPdf is null || qr.LabelPdf.Length == 0)
            throw AppException.NotFound(
                "label_not_found",
                "This code was imported without a printable label. Rotate it to create one.");

        var safeCode = new string(qr.TokenHint.Where(char.IsLetterOrDigit).ToArray());
        return (qr.LabelPdf, $"unifix-label-{safeCode}.pdf");
    }
}
