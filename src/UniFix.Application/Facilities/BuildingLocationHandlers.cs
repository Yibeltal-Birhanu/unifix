using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Facilities;

/// <summary>
/// Tenant-scoped administration of the campus tree. Every handler derives the university
/// from the signed-in user, so a body-supplied university can never cross tenants.
/// </summary>
public static class CampusRules
{
    public static void EnsureAdmin(ICurrentUser current)
    {
        if (!current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();
    }

    public static Guid Tenant(ICurrentUser current) =>
        current.UniversityId ?? throw AppException.Forbidden("Platform accounts do not own campus data.");

    public static string RequireText(string? value, string field, int maxLength = 160)
    {
        var text = (value ?? string.Empty).Trim();
        if (text.Length == 0 || text.Length > maxLength)
            throw AppException.Validation(field, $"{field} must be 1-{maxLength} characters.");
        return text;
    }
}

public sealed class CreateBuildingHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public CreateBuildingHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<BuildingDto> HandleAsync(CreateBuildingRequest request, CancellationToken ct)
    {
        CampusRules.EnsureAdmin(_current);
        var universityId = CampusRules.Tenant(_current);
        var name = CampusRules.RequireText(request.Name, "name");
        var code = CampusRules.RequireText(request.Code, "code", 16).ToUpperInvariant();

        if (await _db.Buildings.AnyAsync(b => b.Code == code, ct))
            throw AppException.Conflict("code_taken", "A building with this code already exists.");

        var building = new Building
        {
            Id = Guid.NewGuid(),
            UniversityId = universityId,
            Name = name,
            Code = code,
            AddressNote = string.IsNullOrWhiteSpace(request.AddressNote) ? null : request.AddressNote.Trim(),
            IsActive = true,
            CreatedAt = DateTime.UtcNow,
            UpdatedAt = DateTime.UtcNow
        };
        _db.Buildings.Add(building);
        await _db.SaveChangesAsync(ct);

        return new BuildingDto(building.Id, building.Name, building.Code, building.AddressNote, building.IsActive);
    }
}

public sealed class UpdateBuildingHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public UpdateBuildingHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<BuildingDto> HandleAsync(Guid id, UpdateBuildingRequest request, CancellationToken ct)
    {
        CampusRules.EnsureAdmin(_current);
        var building = await _db.Buildings.FirstOrDefaultAsync(b => b.Id == id, ct)
            ?? throw AppException.NotFound("building_not_found", "Building not found.");

        if (request.Name is not null) building.Name = CampusRules.RequireText(request.Name, "name");
        if (request.Code is not null)
        {
            var code = CampusRules.RequireText(request.Code, "code", 16).ToUpperInvariant();
            if (await _db.Buildings.AnyAsync(b => b.Code == code && b.Id != id, ct))
                throw AppException.Conflict("code_taken", "A building with this code already exists.");
            building.Code = code;
        }
        if (request.AddressNote is not null)
            building.AddressNote = string.IsNullOrWhiteSpace(request.AddressNote) ? null : request.AddressNote.Trim();
        if (request.IsActive is not null) building.IsActive = request.IsActive.Value;

        await _db.SaveChangesAsync(ct);
        return new BuildingDto(building.Id, building.Name, building.Code, building.AddressNote, building.IsActive);
    }
}

public sealed class CreateLocationHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public CreateLocationHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<LocationDto> HandleAsync(CreateLocationRequest request, CancellationToken ct)
    {
        CampusRules.EnsureAdmin(_current);
        var universityId = CampusRules.Tenant(_current);

        var building = await _db.Buildings.FirstOrDefaultAsync(b => b.Id == request.BuildingId, ct)
            ?? throw AppException.NotFound("building_not_found", "Building not found.");

        if (!Enum.TryParse<LocationType>(request.Type, ignoreCase: true, out var type))
            throw AppException.Validation("type", "Unknown location type.");

        var name = CampusRules.RequireText(request.Name, "name");
        var code = CampusRules.RequireText(request.Code, "code", 32).ToUpperInvariant();

        if (await _db.Locations.AnyAsync(l => l.BuildingId == request.BuildingId && l.Code == code, ct))
            throw AppException.Conflict("code_taken", "A location with this code already exists in this building.");

        if (request.ParentLocationId is { } parentId)
        {
            var parent = await _db.Locations.FirstOrDefaultAsync(l => l.Id == parentId, ct)
                ?? throw AppException.NotFound("parent_not_found", "Parent location not found.");
            if (parent.BuildingId != request.BuildingId)
                throw AppException.Validation("parentLocationId", "The parent must be in the same building.");
        }

        var location = new Location
        {
            Id = Guid.NewGuid(),
            UniversityId = universityId,
            BuildingId = request.BuildingId,
            ParentLocationId = request.ParentLocationId,
            Name = name,
            Code = code,
            Type = type,
            FloorLabel = string.IsNullOrWhiteSpace(request.FloorLabel) ? null : request.FloorLabel.Trim(),
            Description = string.IsNullOrWhiteSpace(request.Description) ? null : request.Description.Trim(),
            IsActive = true,
            CreatedAt = DateTime.UtcNow,
            UpdatedAt = DateTime.UtcNow
        };
        _db.Locations.Add(location);
        await _db.SaveChangesAsync(ct);

        return new LocationDto(
            location.Id, location.BuildingId, building.Name, location.ParentLocationId,
            location.Name, location.Code, location.Type.ToString(), location.FloorLabel, location.IsActive, false);
    }
}

public sealed class UpdateLocationHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public UpdateLocationHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<LocationDto> HandleAsync(Guid id, UpdateLocationRequest request, CancellationToken ct)
    {
        CampusRules.EnsureAdmin(_current);
        var location = await _db.Locations
            .Include(l => l.Building)
            .FirstOrDefaultAsync(l => l.Id == id, ct)
            ?? throw AppException.NotFound("location_not_found", "Location not found.");

        if (request.Name is not null) location.Name = CampusRules.RequireText(request.Name, "name");
        if (request.FloorLabel is not null)
            location.FloorLabel = string.IsNullOrWhiteSpace(request.FloorLabel) ? null : request.FloorLabel.Trim();
        if (request.Description is not null)
            location.Description = string.IsNullOrWhiteSpace(request.Description) ? null : request.Description.Trim();
        if (request.IsActive is not null) location.IsActive = request.IsActive.Value;

        await _db.SaveChangesAsync(ct);

        var hasQr = await _db.FacilityQrCodes.AnyAsync(q => q.LocationId == id && q.IsActive, ct);
        return new LocationDto(
            location.Id, location.BuildingId, location.Building.Name, location.ParentLocationId,
            location.Name, location.Code, location.Type.ToString(), location.FloorLabel, location.IsActive, hasQr);
    }
}

public sealed class GetQrMetadataHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetQrMetadataHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<QrSummaryDto> HandleAsync(Guid locationId, CancellationToken ct)
    {
        CampusRules.EnsureAdmin(_current);
        var qr = await _db.FacilityQrCodes
            .Where(q => q.LocationId == locationId)
            .OrderByDescending(q => q.CreatedAt)
            .Select(q => new QrSummaryDto(q.Id, q.TokenHint, q.CreatedAt, q.RevokedAt, q.RevokeReason))
            .FirstOrDefaultAsync(ct)
            ?? throw AppException.NotFound("qr_not_found", "This location has no QR code yet.");
        return qr;
    }
}
