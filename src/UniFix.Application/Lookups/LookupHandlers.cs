using System.Text.RegularExpressions;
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

/// <summary>Departments available to the admin assignment panel and department console.</summary>
public sealed class ListDepartmentsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public ListDepartmentsHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<IReadOnlyList<DepartmentDto>> HandleAsync(
        bool includeInactive = false,
        CancellationToken ct = default)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var departments = await _db.Departments
            .AsNoTracking()
            .Where(d => includeInactive || d.IsActive)
            .OrderBy(d => d.Name)
            .ToListAsync(ct);

        var deptIds = departments.Select(d => d.Id).ToList();

        var techCounts = await _db.Users
            .AsNoTracking()
            .Where(u => u.DeletedAt == null && u.IsActive && u.DepartmentId != null
                && deptIds.Contains(u.DepartmentId.Value)
                && u.Roles.Any(r => r.Role.Name == RoleName.Technician))
            .GroupBy(u => u.DepartmentId!.Value)
            .Select(g => new { DepartmentId = g.Key, Count = g.Count() })
            .ToDictionaryAsync(x => x.DepartmentId, x => x.Count, ct);

        var reportStatuses = await _db.Reports
            .AsNoTracking()
            .Where(r => r.AssignedDepartmentId != null && deptIds.Contains(r.AssignedDepartmentId.Value))
            .Select(r => new { DepartmentId = r.AssignedDepartmentId!.Value, r.Status })
            .ToListAsync(ct);

        var openCounts = reportStatuses
            .Where(r => r.Status is not (ReportStatus.Resolved or ReportStatus.Rejected or ReportStatus.Withdrawn))
            .GroupBy(r => r.DepartmentId)
            .ToDictionary(g => g.Key, g => g.Count());

        var defaultRoutes = await _db.CategoryDepartments
            .AsNoTracking()
            .Where(cd => cd.IsDefault && deptIds.Contains(cd.DepartmentId))
            .Select(cd => new { cd.DepartmentId, cd.CategoryId })
            .ToListAsync(ct);

        var categoryIdsByDept = defaultRoutes
            .GroupBy(x => x.DepartmentId)
            .ToDictionary(g => g.Key, g => (IReadOnlyList<Guid>)g.Select(x => x.CategoryId).ToList());

        return departments.Select(d => new DepartmentDto(
            d.Id,
            d.Name,
            d.Code,
            d.Email,
            d.IsActive,
            techCounts.GetValueOrDefault(d.Id, 0),
            openCounts.GetValueOrDefault(d.Id, 0),
            categoryIdsByDept.GetValueOrDefault(d.Id, Array.Empty<Guid>()))).ToList();
    }
}

public static class AdminLookupRules
{
    public static void EnsureAdmin(ICurrentUser current)
    {
        if (!current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();
    }

    public static Guid RequireTenant(ICurrentUser current) =>
        current.UniversityId ?? throw AppException.Forbidden("Platform accounts do not own campus data.");

    public static string RequireName(string? value, string field = "name", int max = 120)
    {
        var trimmed = (value ?? string.Empty).Trim();
        if (trimmed.Length == 0 || trimmed.Length > max)
            throw AppException.Validation(field, $"{field} must be 1-{max} characters.");
        return trimmed;
    }

    public static string RequireCode(string? value)
    {
        var code = (value ?? string.Empty).Trim().ToUpperInvariant();
        if (!Regex.IsMatch(code, "^[A-Z0-9_-]{2,16}$"))
            throw AppException.Validation("code", "Code must be 2-16 uppercase letters, digits, '-' or '_'.");
        return code;
    }

    public static string? OptionalEmail(string? value)
    {
        if (string.IsNullOrWhiteSpace(value)) return null;
        var email = value.Trim();
        if (email.Length > 200 || !email.Contains('@') || email.StartsWith('@') || email.EndsWith('@'))
            throw AppException.Validation("email", "Enter a valid email address.");
        return email;
    }

    public static PriorityLevel ParsePriority(string? value)
    {
        if (!Enum.TryParse<PriorityLevel>(value, ignoreCase: true, out var priority))
            throw AppException.Validation("defaultPriority", $"Unknown priority '{value}'.");
        return priority;
    }

    public static int RequireSlaHours(int slaHours)
    {
        if (slaHours is < 1 or > 8760)
            throw AppException.Validation("slaHours", "SLA hours must be between 1 and 8760.");
        return slaHours;
    }
}

public sealed class CreateDepartmentHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public CreateDepartmentHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<DepartmentDto> HandleAsync(CreateDepartmentRequest request, CancellationToken ct)
    {
        AdminLookupRules.EnsureAdmin(_current);
        var universityId = AdminLookupRules.RequireTenant(_current);
        var name = AdminLookupRules.RequireName(request.Name);
        var code = AdminLookupRules.RequireCode(request.Code);
        var email = AdminLookupRules.OptionalEmail(request.Email);

        if (await _db.Departments.AnyAsync(d => d.Code == code, ct))
            throw AppException.Conflict("code_taken", "A department with this code already exists.");

        var now = DateTime.UtcNow;
        var department = new Department
        {
            Id = Guid.NewGuid(),
            UniversityId = universityId,
            Name = name,
            Code = code,
            Email = email,
            IsActive = true,
            CreatedAt = now,
            UpdatedAt = now
        };
        _db.Departments.Add(department);
        await _db.SaveChangesAsync(ct);

        return new DepartmentDto(department.Id, department.Name, department.Code, department.Email,
            department.IsActive, 0, 0, Array.Empty<Guid>());
    }
}

public sealed class UpdateDepartmentHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public UpdateDepartmentHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<DepartmentDto> HandleAsync(Guid id, UpdateDepartmentRequest request, CancellationToken ct)
    {
        AdminLookupRules.EnsureAdmin(_current);
        var department = await _db.Departments.FirstOrDefaultAsync(d => d.Id == id, ct)
            ?? throw AppException.NotFound("department_not_found", "Department not found.");

        if (request.Name is not null)
            department.Name = AdminLookupRules.RequireName(request.Name);

        if (request.Code is not null)
        {
            var code = AdminLookupRules.RequireCode(request.Code);
            if (await _db.Departments.AnyAsync(d => d.Code == code && d.Id != id, ct))
                throw AppException.Conflict("code_taken", "A department with this code already exists.");
            department.Code = code;
        }

        if (request.Email is not null)
            department.Email = AdminLookupRules.OptionalEmail(request.Email);

        if (request.IsActive is not null)
            department.IsActive = request.IsActive.Value;

        department.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);

        var techCount = await _db.Users.AsNoTracking()
            .CountAsync(u => u.DeletedAt == null && u.IsActive && u.DepartmentId == id
                && u.Roles.Any(r => r.Role.Name == RoleName.Technician), ct);
        var statuses = await _db.Reports.AsNoTracking()
            .Where(r => r.AssignedDepartmentId == id)
            .Select(r => r.Status)
            .ToListAsync(ct);
        var openCount = statuses.Count(s => s is not (ReportStatus.Resolved or ReportStatus.Rejected or ReportStatus.Withdrawn));
        var categoryIds = await _db.CategoryDepartments.AsNoTracking()
            .Where(cd => cd.DepartmentId == id && cd.IsDefault)
            .Select(cd => cd.CategoryId)
            .ToListAsync(ct);

        return new DepartmentDto(department.Id, department.Name, department.Code, department.Email,
            department.IsActive, techCount, openCount, categoryIds);
    }
}

public sealed class ManageCategoriesHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public ManageCategoriesHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<IReadOnlyList<CategorySettingDto>> HandleAsync(
        bool includeInactive, CancellationToken ct)
    {
        AdminLookupRules.EnsureAdmin(_current);

        var categories = await _db.Categories
            .AsNoTracking()
            .Where(c => includeInactive || c.IsActive)
            .OrderBy(c => c.SortOrder)
            .ThenBy(c => c.Name)
            .ToListAsync(ct);

        var categoryIds = categories.Select(c => c.Id).ToList();
        var routes = await _db.CategoryDepartments
            .AsNoTracking()
            .Include(cd => cd.Department)
            .Where(cd => cd.IsDefault && categoryIds.Contains(cd.CategoryId))
            .ToDictionaryAsync(cd => cd.CategoryId, ct);

        return categories.Select(c =>
        {
            routes.TryGetValue(c.Id, out var route);
            return new CategorySettingDto(
                c.Id,
                c.Name,
                c.Code,
                c.DefaultPriority.ToString(),
                c.SlaHours,
                c.SortOrder,
                c.IsActive,
                route?.DepartmentId,
                route?.Department?.Name);
        }).ToList();
    }
}

public sealed class CreateCategoryHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public CreateCategoryHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<CategorySettingDto> HandleAsync(CreateCategoryRequest request, CancellationToken ct)
    {
        AdminLookupRules.EnsureAdmin(_current);
        var universityId = AdminLookupRules.RequireTenant(_current);
        var name = AdminLookupRules.RequireName(request.Name);
        var code = AdminLookupRules.RequireCode(request.Code);
        var priority = AdminLookupRules.ParsePriority(request.DefaultPriority);
        var slaHours = AdminLookupRules.RequireSlaHours(request.SlaHours);

        if (await _db.Categories.AnyAsync(c => c.Code == code, ct))
            throw AppException.Conflict("code_taken", "A category with this code already exists.");

        Department? department = null;
        if (request.DefaultDepartmentId is { } deptId)
        {
            department = await _db.Departments.FirstOrDefaultAsync(d => d.Id == deptId && d.IsActive, ct)
                ?? throw AppException.Validation("defaultDepartmentId", "Choose an active department.");
        }

        var now = DateTime.UtcNow;
        var category = new Category
        {
            Id = Guid.NewGuid(),
            UniversityId = universityId,
            Name = name,
            Code = code,
            DefaultPriority = priority,
            SlaHours = slaHours,
            SortOrder = request.SortOrder,
            IsActive = true,
            CreatedAt = now,
            UpdatedAt = now
        };
        _db.Categories.Add(category);

        if (department is not null)
        {
            _db.CategoryDepartments.Add(new CategoryDepartment
            {
                CategoryId = category.Id,
                DepartmentId = department.Id,
                IsDefault = true
            });
        }

        await _db.SaveChangesAsync(ct);

        return new CategorySettingDto(
            category.Id, category.Name, category.Code, category.DefaultPriority.ToString(),
            category.SlaHours, category.SortOrder, category.IsActive,
            department?.Id, department?.Name);
    }
}

public sealed class UpdateCategoryHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public UpdateCategoryHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<CategorySettingDto> HandleAsync(
        Guid id, UpdateCategoryRequest request, CancellationToken ct)
    {
        AdminLookupRules.EnsureAdmin(_current);
        var category = await _db.Categories.FirstOrDefaultAsync(c => c.Id == id, ct)
            ?? throw AppException.NotFound("category_not_found", "Category not found.");

        if (request.Name is not null)
            category.Name = AdminLookupRules.RequireName(request.Name);

        if (request.Code is not null)
        {
            var code = AdminLookupRules.RequireCode(request.Code);
            if (await _db.Categories.AnyAsync(c => c.Code == code && c.Id != id, ct))
                throw AppException.Conflict("code_taken", "A category with this code already exists.");
            category.Code = code;
        }

        if (request.DefaultPriority is not null)
            category.DefaultPriority = AdminLookupRules.ParsePriority(request.DefaultPriority);

        if (request.SlaHours is not null)
            category.SlaHours = AdminLookupRules.RequireSlaHours(request.SlaHours.Value);

        if (request.SortOrder is not null)
            category.SortOrder = request.SortOrder.Value;

        if (request.IsActive is not null)
            category.IsActive = request.IsActive.Value;

        if (request.ClearDefaultDepartment || request.DefaultDepartmentId is not null)
        {
            await CategoryRoutingHelper.SetDefaultDepartmentAsync(
                _db, id, request.ClearDefaultDepartment ? null : request.DefaultDepartmentId, ct);
        }

        category.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);

        var route = await _db.CategoryDepartments
            .AsNoTracking()
            .Include(cd => cd.Department)
            .FirstOrDefaultAsync(cd => cd.CategoryId == id && cd.IsDefault, ct);

        return new CategorySettingDto(
            category.Id, category.Name, category.Code, category.DefaultPriority.ToString(),
            category.SlaHours, category.SortOrder, category.IsActive,
            route?.DepartmentId, route?.Department?.Name);
    }
}

public sealed class SetCategoryDefaultDepartmentHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public SetCategoryDefaultDepartmentHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<CategorySettingDto> HandleAsync(
        Guid categoryId, SetCategoryDefaultDepartmentRequest request, CancellationToken ct)
    {
        AdminLookupRules.EnsureAdmin(_current);
        var category = await _db.Categories.FirstOrDefaultAsync(c => c.Id == categoryId, ct)
            ?? throw AppException.NotFound("category_not_found", "Category not found.");

        await CategoryRoutingHelper.SetDefaultDepartmentAsync(_db, categoryId, request.DepartmentId, ct);
        await _db.SaveChangesAsync(ct);

        var route = await _db.CategoryDepartments
            .AsNoTracking()
            .Include(cd => cd.Department)
            .FirstOrDefaultAsync(cd => cd.CategoryId == categoryId && cd.IsDefault, ct);

        return new CategorySettingDto(
            category.Id, category.Name, category.Code, category.DefaultPriority.ToString(),
            category.SlaHours, category.SortOrder, category.IsActive,
            route?.DepartmentId, route?.Department?.Name);
    }
}

internal static class CategoryRoutingHelper
{
    public static async Task SetDefaultDepartmentAsync(
        IUniFixDbContext db, Guid categoryId, Guid? departmentId, CancellationToken ct)
    {
        if (departmentId is { } id)
        {
            var deptExists = await db.Departments.AnyAsync(d => d.Id == id && d.IsActive, ct);
            if (!deptExists)
                throw AppException.Validation("departmentId", "Choose an active department.");
        }

        // Clear any prior default first so PostgreSQL's partial unique index
        // ux_category_default_department never sees two concurrent defaults.
        await db.CategoryDepartments
            .Where(cd => cd.CategoryId == categoryId && cd.IsDefault && cd.DepartmentId != departmentId)
            .ExecuteUpdateAsync(s => s.SetProperty(cd => cd.IsDefault, false), ct);

        if (departmentId is { } targetId)
        {
            var match = await db.CategoryDepartments
                .FirstOrDefaultAsync(cd => cd.CategoryId == categoryId && cd.DepartmentId == targetId, ct);
            if (match is not null)
                match.IsDefault = true;
            else
                db.CategoryDepartments.Add(new CategoryDepartment
                {
                    CategoryId = categoryId,
                    DepartmentId = targetId,
                    IsDefault = true
                });
        }
    }
}
