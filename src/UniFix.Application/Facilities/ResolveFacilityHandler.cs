using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Facilities;

public static class QrToken
{
    /// <summary>Accepts a bare token or a scanned URL ending in /f/{token}.</summary>
    public static string Normalize(string raw)
    {
        var value = raw.Trim();
        var marker = value.LastIndexOf("/f/", StringComparison.OrdinalIgnoreCase);
        return marker >= 0 ? value[(marker + 3)..] : value;
    }

    public static byte[] Hash(string raw) => Hashing.Sha256(Normalize(raw));
}

public sealed class ResolveFacilityHandler
{
    private readonly IUniFixDbContext _db;

    public ResolveFacilityHandler(IUniFixDbContext db) => _db = db;

    public async Task<FacilityDto> HandleAsync(string token, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(token) || token.Length > 256)
            throw AppException.NotFound("qr_not_found", "This QR code is not recognised.");

        var hash = QrToken.Hash(token);

        var qr = await _db.FacilityQrCodes
            .IgnoreQueryFilters()
            .Include(q => q.Location).ThenInclude(l => l.Building)
            .FirstOrDefaultAsync(q => q.TokenHash == hash, ct);

        if (qr is null)
            throw AppException.NotFound("qr_not_found", "This QR code is not recognised.");

        if (!qr.IsActive)
            throw new AppException(410, "qr_revoked",
                "This QR code has been replaced. Scan the new label on the door or choose the room manually.");

        if (!qr.Location.IsActive || !qr.Location.Building.IsActive)
            throw new AppException(403, "facility_inactive",
                "This facility is not currently open for reporting.");

        var university = await _db.Universities
            .AsNoTracking()
            .FirstAsync(u => u.Id == qr.UniversityId, ct);

        var categories = await _db.Categories
            .IgnoreQueryFilters()
            .AsNoTracking()
            .Where(c => c.UniversityId == qr.UniversityId && c.IsActive)
            .OrderBy(c => c.SortOrder)
            .Select(c => new CategoryRefDto(c.Id, c.Name, c.Code, c.DefaultPriority.ToString()))
            .ToListAsync(ct);

        return new FacilityDto(
            qr.Location.Id,
            qr.Location.Name,
            qr.Location.Code,
            qr.Location.Type.ToString(),
            qr.Location.FloorLabel,
            new BuildingRefDto(qr.Location.Building.Id, qr.Location.Building.Name, qr.Location.Building.Code),
            new UniversityRefDto(university.Id, university.Name, university.Code),
            categories);
    }
}
