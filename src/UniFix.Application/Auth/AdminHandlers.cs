using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Auth;

public sealed class ListUsersHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public ListUsersHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    /// <summary>Lists accounts, optionally filtered by admission status so admins can
    /// open the join-request queue with <c>?approvalStatus=Pending</c>.</summary>
    public async Task<IReadOnlyList<UserDetailDto>> HandleAsync(
        string? approvalStatus, CancellationToken ct)
    {
        AdminRules.EnsureManager(_current);

        var query = _db.Users
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .Include(u => u.University)
            .Where(u => u.DeletedAt == null);

        if (!_current.IsInRole(RoleName.SuperAdmin))
            query = query.Where(u => u.UniversityId == _current.UniversityId);

        if (!string.IsNullOrWhiteSpace(approvalStatus))
        {
            if (!Enum.TryParse<ApprovalStatus>(approvalStatus, ignoreCase: true, out var status))
                throw AppException.Validation("approvalStatus",
                    "Approval status must be Approved, Pending or Rejected.");
            query = query.Where(u => u.ApprovalStatus == status);
        }

        var users = await query.OrderBy(u => u.FullName).ToListAsync(ct);
        return users.Select(AdminRules.ToDto).ToList();
    }
}

public sealed class CreateUserHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IPasswordHasher _hasher;

    public CreateUserHandler(IUniFixDbContext db, ICurrentUser current, IPasswordHasher hasher)
    {
        _db = db;
        _current = current;
        _hasher = hasher;
    }

    public async Task<UserDetailDto> HandleAsync(CreateUserRequest request, CancellationToken ct)
    {
        AdminRules.EnsureManager(_current);

        var universityId = _current.IsInRole(RoleName.SuperAdmin)
            ? request.UniversityId
            : _current.UniversityId;
        if (universityId is null)
            throw AppException.Validation("universityId", "A university is required.");

        var university = await _db.Universities
            .FirstOrDefaultAsync(u => u.Id == universityId && u.IsActive, ct)
            ?? throw AppException.Validation("universityId", "Unknown or inactive university.");

        var email = (request.Email ?? string.Empty).Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(request.FullName))
            throw AppException.Validation("fullName", "Full name is required.");
        if (await _db.Users.AnyAsync(u => u.UniversityId == universityId && u.Email == email
                && u.DeletedAt == null, ct))
            throw new AppException(409, "email_taken", "An account with this email already exists.");

        PasswordRules.EnsureValid(request.Password);
        var roles = AdminRules.ParseRoles(request.Roles);
        var departmentId = await AdminRules.ResolveDepartmentAsync(
            _db, universityId, request.DepartmentId, roles.Contains(RoleName.Technician), ct);
        var now = DateTime.UtcNow;
        var id = Guid.NewGuid();

        var user = new User
        {
            Id = id,
            UniversityId = universityId,
            DepartmentId = departmentId,
            FullName = request.FullName.Trim(),
            Email = email,
            UniversityIdNumber = string.IsNullOrWhiteSpace(request.UniversityIdNumber) ? null : request.UniversityIdNumber.Trim(),
            Phone = string.IsNullOrWhiteSpace(request.Phone) ? null : request.Phone.Trim(),
            PasswordHash = _hasher.Hash(request.Password!),
            CreatedAt = now,
            UpdatedAt = now,
            Roles = roles.Select(r => new UserRole
            {
                UserId = id,
                RoleId = AdminRules.RoleId(r),
                GrantedAt = now
            }).ToList()
        };

        _db.Users.Add(user);
        await _db.SaveChangesAsync(ct);

        return new UserDetailDto(user.Id, user.FullName, user.Email,
            roles.Select(r => r.ToString()).ToList(), user.IsActive, user.MustChangePassword,
            user.FailedLoginCount, user.LockedUntil, user.LastLoginAt,
            new UniversityRefDto(university.Id, university.Name, university.Code), user.DepartmentId,
            user.UniversityIdNumber, user.ApprovalStatus.ToString(), user.ApprovedAt);
    }
}

public sealed class UpdateUserHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IPasswordHasher _hasher;

    public UpdateUserHandler(IUniFixDbContext db, ICurrentUser current, IPasswordHasher hasher)
    {
        _db = db;
        _current = current;
        _hasher = hasher;
    }

    public async Task<UserDetailDto> HandleAsync(Guid id, UpdateUserRequest request, CancellationToken ct)
    {
        AdminRules.EnsureManager(_current);

        var query = _db.Users
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .Include(u => u.University)
            .Where(u => u.Id == id && u.DeletedAt == null);

        if (!_current.IsInRole(RoleName.SuperAdmin))
            query = query.Where(u => u.UniversityId == _current.UniversityId);

        var user = await query.FirstOrDefaultAsync(ct)
            ?? throw AppException.NotFound("user_not_found", "User not found.");

        var roles = request.Roles is null ? null : AdminRules.ParseRoles(request.Roles);
        var departmentId = await AdminRules.ResolveDepartmentAsync(
            _db, user.UniversityId, request.DepartmentId, false, ct);
        if (departmentId is not null) user.DepartmentId = departmentId;
        if (roles?.Contains(RoleName.Technician) == true && user.DepartmentId is null)
            throw AppException.Validation("departmentId", "Choose a department for this technician.");

        if (request.FullName is not null)
        {
            if (string.IsNullOrWhiteSpace(request.FullName))
                throw AppException.Validation("fullName", "Full name cannot be empty.");
            user.FullName = request.FullName.Trim();
        }
        if (request.Phone is not null)
            user.Phone = string.IsNullOrWhiteSpace(request.Phone) ? null : request.Phone.Trim();

        var now = DateTime.UtcNow;
        var revokeSessions = false;

        if (request.IsActive is { } isActive)
        {
            user.IsActive = isActive;
            if (!isActive) revokeSessions = true;
        }

        if (roles is not null)
        {
            _db.UserRoles.RemoveRange(user.Roles);
            user.Roles.Clear();
            foreach (var role in roles)
                user.Roles.Add(new UserRole
                {
                    UserId = user.Id, RoleId = AdminRules.RoleId(role), GrantedAt = now
                });
        }

        if (request.NewPassword is not null)
        {
            PasswordRules.EnsureValid(request.NewPassword);
            user.PasswordHash = _hasher.Hash(request.NewPassword);
            user.MustChangePassword = false;
            user.FailedLoginCount = 0;
            user.LockedUntil = null;
            revokeSessions = true;
        }

        if (revokeSessions)
        {
            var sessions = await _db.RefreshTokens
                .Where(t => t.UserId == user.Id && t.RevokedAt == null)
                .ToListAsync(ct);
            foreach (var session in sessions) session.RevokedAt = now;
        }

        user.UpdatedAt = now;
        await _db.SaveChangesAsync(ct);

        return AdminRules.ToDto(user);
    }
}

public sealed class DeleteUserHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public DeleteUserHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<UserDetailDto> HandleAsync(Guid id, CancellationToken ct)
    {
        AdminRules.EnsureManager(_current);

        var query = _db.Users
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .Include(u => u.University)
            .Where(u => u.Id == id && u.DeletedAt == null);

        if (!_current.IsInRole(RoleName.SuperAdmin))
            query = query.Where(u => u.UniversityId == _current.UniversityId);

        var user = await query.FirstOrDefaultAsync(ct)
            ?? throw AppException.NotFound("user_not_found", "User not found.");

        if (user.Id == _current.UserId)
            throw AppException.Validation("id", "You cannot delete your own account.");
        if (user.Roles.Any(r => r.Role.Name == RoleName.SuperAdmin))
            throw AppException.Forbidden();

        var now = DateTime.UtcNow;
        // reports.reporter_id is on delete restrict, so the account row stays as an
        // audit anchor. deleted_at removes it from lists and blocks sign-in.
        user.DeletedAt = now;
        user.IsActive = false;
        user.UpdatedAt = now;

        var sessions = await _db.RefreshTokens
            .Where(t => t.UserId == user.Id && t.RevokedAt == null)
            .ToListAsync(ct);
        foreach (var session in sessions) session.RevokedAt = now;

        await _db.SaveChangesAsync(ct);

        return AdminRules.ToDto(user);
    }
}

/// <summary>
/// Decides a self-service sign-up. Only an admin of the account's own university
/// (or a super admin) can move it out of Pending, and only out of Pending: the
/// decision is recorded with who made it and when, so the join-request queue has
/// an audit trail. A rejected account can never sign in.
/// </summary>
public sealed class ApproveUserHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public ApproveUserHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public Task<UserDetailDto> HandleAsync(Guid id, CancellationToken ct) =>
        ApprovalRules.SetStatusAsync(_db, _current, id, ApprovalStatus.Approved, ct);
}

public sealed class RejectUserHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public RejectUserHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public Task<UserDetailDto> HandleAsync(Guid id, CancellationToken ct) =>
        ApprovalRules.SetStatusAsync(_db, _current, id, ApprovalStatus.Rejected, ct);
}

internal static class ApprovalRules
{
    public static async Task<UserDetailDto> SetStatusAsync(
        IUniFixDbContext db, ICurrentUser current, Guid id, ApprovalStatus target, CancellationToken ct)
    {
        AdminRules.EnsureManager(current);

        var query = db.Users
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .Include(u => u.University)
            .Where(u => u.Id == id && u.DeletedAt == null);

        if (!current.IsInRole(RoleName.SuperAdmin))
            query = query.Where(u => u.UniversityId == current.UniversityId);

        var user = await query.FirstOrDefaultAsync(ct)
            ?? throw AppException.NotFound("user_not_found", "User not found.");

        if (user.ApprovalStatus != ApprovalStatus.Pending)
            throw AppException.Conflict("not_pending",
                "This account is not waiting for a decision.");

        var now = DateTime.UtcNow;
        user.ApprovalStatus = target;
        user.ApprovedBy = current.UserId;
        user.ApprovedAt = now;
        user.UpdatedAt = now;

        await db.SaveChangesAsync(ct);

        return AdminRules.ToDto(user);
    }
}

public sealed class CreateUniversityHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public CreateUniversityHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<UniversityDto> HandleAsync(CreateUniversityRequest request, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.SuperAdmin)) throw AppException.Forbidden();

        var code = (request.Code ?? string.Empty).Trim().ToUpperInvariant();
        if (!Regex.IsMatch(code, "^[A-Z]{2,8}$"))
            throw AppException.Validation("code", "Code must be 2-8 uppercase letters.");
        if (string.IsNullOrWhiteSpace(request.Name))
            throw AppException.Validation("name", "University name is required.");
        if (await _db.Universities.AnyAsync(u => u.Code == code, ct))
            throw new AppException(409, "code_taken", "A university with this code already exists.");

        var university = new University
        {
            Id = Guid.NewGuid(),
            Name = request.Name.Trim(),
            Code = code,
            Timezone = string.IsNullOrWhiteSpace(request.Timezone)
                ? "Africa/Addis_Ababa"
                : request.Timezone.Trim(),
            IsActive = true,
            CreatedAt = DateTime.UtcNow,
            UpdatedAt = DateTime.UtcNow
        };

        _db.Universities.Add(university);
        await _db.SaveChangesAsync(ct);

        return new UniversityDto(university.Id, university.Name, university.Code,
            university.Timezone, university.IsActive, university.CreatedAt);
    }
}

public sealed class ListUniversitiesHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public ListUniversitiesHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<IReadOnlyList<UniversityDto>> HandleAsync(CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.SuperAdmin)) throw AppException.Forbidden();

        var universities = await _db.Universities.OrderBy(u => u.Code).ToListAsync(ct);
        return universities.Select(u => new UniversityDto(u.Id, u.Name, u.Code,
            u.Timezone, u.IsActive, u.CreatedAt)).ToList();
    }
}

public static class AdminRules
{
    public static void EnsureManager(ICurrentUser current)
    {
        if (!current.IsInRole(RoleName.Admin) && !current.IsInRole(RoleName.SuperAdmin))
            throw AppException.Forbidden();
    }

    public static short RoleId(RoleName role) => (short)((short)role + 1);

    public static IReadOnlyList<RoleName> ParseRoles(IReadOnlyList<string>? values)
    {
        if (values is null || values.Count == 0) return new[] { RoleName.Student };

        var roles = new List<RoleName>();
        foreach (var value in values)
        {
            if (!Enum.TryParse<RoleName>(value, ignoreCase: true, out var role))
                throw AppException.Validation("roles", $"Unknown role '{value}'.");
            if (role == RoleName.SuperAdmin)
                throw AppException.Validation("roles", "SuperAdmin cannot be granted here.");
            if (!roles.Contains(role)) roles.Add(role);
        }
        return roles;
    }

    public static async Task<Guid?> ResolveDepartmentAsync(
        IUniFixDbContext db,
        Guid? universityId,
        Guid? departmentId,
        bool required,
        CancellationToken ct)
    {
        if (departmentId is null)
        {
            if (required)
                throw AppException.Validation("departmentId", "Choose a department for this technician.");
            return null;
        }

        var exists = await db.Departments.AnyAsync(
            d => d.Id == departmentId && d.UniversityId == universityId && d.IsActive, ct);
        if (!exists)
            throw AppException.Validation("departmentId", "Choose an active department in this university.");
        return departmentId;
    }

    public static UserDetailDto ToDto(User user) => new(
        user.Id, user.FullName, user.Email,
        // Newly added UserRole rows have no loaded Role navigation until the next
        // query, so fall back to the seeded id order (1..4 = RoleName order).
        user.Roles
            .Select(r => r.Role is not null
                ? r.Role.Name.ToString()
                : ((RoleName)(r.RoleId - 1)).ToString())
            .Distinct()
            .ToList(),
        user.IsActive, user.MustChangePassword, user.FailedLoginCount, user.LockedUntil,
        user.LastLoginAt,
        user.University is null
            ? null
            : new UniversityRefDto(user.University.Id, user.University.Name, user.University.Code),
        user.DepartmentId,
        user.UniversityIdNumber, user.ApprovalStatus.ToString(), user.ApprovedAt);
}

public sealed class GetUniversitySettingsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetUniversitySettingsHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<UniversitySettingsDto> HandleAsync(CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin) || _current.UniversityId is not { } universityId)
            throw AppException.Forbidden();

        var university = await _db.Universities.AsNoTracking()
            .FirstOrDefaultAsync(u => u.Id == universityId, ct)
            ?? throw AppException.NotFound("university_not_found", "University not found.");

        var activeDepts = await _db.Departments.AsNoTracking().CountAsync(d => d.IsActive, ct);
        var activeCats = await _db.Categories.AsNoTracking().CountAsync(c => c.IsActive, ct);
        var activeBuildings = await _db.Buildings.AsNoTracking().CountAsync(b => b.IsActive, ct);
        var activeLocations = await _db.Locations.AsNoTracking().CountAsync(l => l.IsActive, ct);

        return new UniversitySettingsDto(
            university.Id,
            university.Name,
            university.Code,
            university.Timezone,
            university.IsActive,
            university.CreatedAt,
            university.UpdatedAt,
            activeDepts,
            activeCats,
            activeBuildings,
            activeLocations,
            university.UrgentSlaHours,
            university.HighSlaHours,
            university.NormalSlaHours,
            university.LowSlaHours,
            university.JoinCode);
    }
}

public sealed class UpdateUniversitySettingsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public UpdateUniversitySettingsHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<UniversitySettingsDto> HandleAsync(
        UpdateUniversitySettingsRequest request, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin) || _current.UniversityId is not { } universityId)
            throw AppException.Forbidden();

        var university = await _db.Universities
            .FirstOrDefaultAsync(u => u.Id == universityId, ct)
            ?? throw AppException.NotFound("university_not_found", "University not found.");

        if (request.Name is not null)
        {
            var name = request.Name.Trim();
            if (name.Length == 0 || name.Length > 160)
                throw AppException.Validation("name", "University name must be 1-160 characters.");
            university.Name = name;
        }

        if (request.Code is not null)
        {
            var code = NormalizeUniversityCode(request.Code);
            if (await _db.Universities.AnyAsync(u => u.Code == code && u.Id != universityId, ct))
                throw AppException.Conflict("code_taken", "A university with this code already exists.");
            university.Code = code;
        }

        if (request.Timezone is not null)
        {
            var tz = request.Timezone.Trim();
            if (tz.Length == 0 || tz.Length > 80 || !TryValidTimeZone(tz))
                throw AppException.Validation("timezone", "Enter a valid timezone identifier (for example Africa/Addis_Ababa).");
            university.Timezone = tz;
        }

        if (request.UrgentSlaHours is { } urgentHours)
            university.UrgentSlaHours = RequirePrioritySlaHours(urgentHours, "urgentSlaHours");
        if (request.HighSlaHours is { } highHours)
            university.HighSlaHours = RequirePrioritySlaHours(highHours, "highSlaHours");
        if (request.NormalSlaHours is { } normalHours)
            university.NormalSlaHours = RequirePrioritySlaHours(normalHours, "normalSlaHours");
        if (request.LowSlaHours is { } lowHours)
            university.LowSlaHours = RequirePrioritySlaHours(lowHours, "lowSlaHours");

        // Absent/null keeps the current code; an empty string closes community
        // sign-up; anything else publishes a new code.
        if (request.JoinCode is not null)
            university.JoinCode = SignUpRules.ValidateJoinCode(request.JoinCode);

        university.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);

        var activeDepts = await _db.Departments.AsNoTracking().CountAsync(d => d.IsActive, ct);
        var activeCats = await _db.Categories.AsNoTracking().CountAsync(c => c.IsActive, ct);
        var activeBuildings = await _db.Buildings.AsNoTracking().CountAsync(b => b.IsActive, ct);
        var activeLocations = await _db.Locations.AsNoTracking().CountAsync(l => l.IsActive, ct);

        return new UniversitySettingsDto(
            university.Id,
            university.Name,
            university.Code,
            university.Timezone,
            university.IsActive,
            university.CreatedAt,
            university.UpdatedAt,
            activeDepts,
            activeCats,
            activeBuildings,
            activeLocations,
            university.UrgentSlaHours,
            university.HighSlaHours,
            university.NormalSlaHours,
            university.LowSlaHours,
            university.JoinCode);
    }

    public static int RequirePrioritySlaHours(int hours, string field)
    {
        if (hours is < 1 or > 8760)
            throw AppException.Validation(field, "Priority SLA hours must be between 1 and 8760.");
        return hours;
    }

    public static string NormalizeUniversityCode(string? value)
    {
        var code = (value ?? string.Empty).Trim().ToUpperInvariant();
        if (!Regex.IsMatch(code, "^[A-Z]{2,8}$"))
            throw AppException.Validation("code", "Code must be 2-8 uppercase letters.");
        return code;
    }

    private static bool TryValidTimeZone(string id)
    {
        if (TimeZoneInfo.TryFindSystemTimeZoneById(id, out _))
            return true;
        return TimeZoneInfo.TryConvertIanaIdToWindowsId(id, out _);
    }
}
