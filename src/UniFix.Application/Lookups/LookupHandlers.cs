using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Lookups;

public sealed class ListBuildingsHandler
{
    private readonly IUniFixDbContext _db;

    public ListBuildingsHandler(IUniFixDbContext db) => _db = db;

    public async Task<IReadOnlyList<BuildingDto>> HandleAsync(
        bool includeInactive,
        CancellationToken ct) =>
        await _db.Buildings
            .AsNoTracking()
            .Where(b => includeInactive || b.IsActive)
            .OrderBy(b => b.Name)
            .Select(b => new BuildingDto(b.Id, b.Name, b.Code, b.AddressNote, b.IsActive))
            .ToListAsync(ct);
}

public sealed class ListLocationsHandler
{
    private readonly IUniFixDbContext _db;

    public ListLocationsHandler(IUniFixDbContext db) => _db = db;

    public async Task<IReadOnlyList<LocationDto>> HandleAsync(
        Guid? buildingId,
        string? search,
        bool includeInactive,
        CancellationToken ct)
    {
        var query = _db.Locations.AsNoTracking().Where(l => includeInactive || l.IsActive);

        if (buildingId is { } id)
            query = query.Where(l => l.BuildingId == id);

        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = $"%{search.Trim().ToLowerInvariant()}%";
            query = query.Where(l =>
                EF.Functions.Like(l.Name.ToLower(), term) ||
                EF.Functions.Like(l.Code.ToLower(), term));
        }

        return await query
            .OrderBy(l => l.Building.Name).ThenBy(l => l.Code)
            .Select(l => new LocationDto(
                l.Id,
                l.BuildingId,
                l.Building.Name,
                l.ParentLocationId,
                l.Name,
                l.Code,
                l.Type.ToString(),
                l.FloorLabel,
                l.IsActive,
                _db.FacilityQrCodes.Any(q => q.LocationId == l.Id && q.IsActive)))
            .ToListAsync(ct);
    }
}

public sealed class GetLocationHandler
{
    private readonly IUniFixDbContext _db;

    public GetLocationHandler(IUniFixDbContext db) => _db = db;

    public async Task<LocationDto?> HandleAsync(Guid id, CancellationToken ct) =>
        await _db.Locations
            .AsNoTracking()
            .Where(l => l.Id == id)
            .Select(l => new LocationDto(
                l.Id,
                l.BuildingId,
                l.Building.Name,
                l.ParentLocationId,
                l.Name,
                l.Code,
                l.Type.ToString(),
                l.FloorLabel,
                l.IsActive,
                _db.FacilityQrCodes.Any(q => q.LocationId == l.Id && q.IsActive)))
            .FirstOrDefaultAsync(ct);
}

public sealed class ListCategoriesHandler
{
    private readonly IUniFixDbContext _db;

    public ListCategoriesHandler(IUniFixDbContext db) => _db = db;

    public async Task<IReadOnlyList<CategoryRefDto>> HandleAsync(CancellationToken ct) =>
        await _db.Categories
            .AsNoTracking()
            .Where(c => c.IsActive)
            .OrderBy(c => c.SortOrder)
            .Select(c => new CategoryRefDto(c.Id, c.Name, c.Code, c.DefaultPriority.ToString()))
            .ToListAsync(ct);
}

/// <summary>Departments available to the admin assignment panel.</summary>
public sealed class ListDepartmentsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public ListDepartmentsHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<IReadOnlyList<DepartmentDto>> HandleAsync(CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        return await _db.Departments
            .AsNoTracking()
            .Where(d => d.IsActive)
            .OrderBy(d => d.Name)
            .Select(d => new DepartmentDto(d.Id, d.Name, d.Code))
            .ToListAsync(ct);
    }
}
