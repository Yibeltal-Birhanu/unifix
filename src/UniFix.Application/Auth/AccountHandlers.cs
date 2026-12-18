using System.Security.Cryptography;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Auth;

public sealed class RegisterHandler
{
    private readonly IUniFixDbContext _db;
    private readonly IPasswordHasher _hasher;
    private readonly IdentityOptions _options;

    public RegisterHandler(
        IUniFixDbContext db,
        IPasswordHasher hasher,
        IOptions<IdentityOptions> options)
    {
        _db = db;
        _hasher = hasher;
        _options = options.Value;
    }

    /// <summary>
    /// Creates a self-service account in the Pending state. No token is issued:
    /// a university admin must approve the account before it can sign in, which is
    /// what stops an outsider from walking in as a community worker.
    /// </summary>
    public async Task<RegisterResponse> HandleAsync(RegisterRequest request, CancellationToken ct)
    {
        if (!_options.AllowSelfRegistration)
            throw new AppException(403, "registration_disabled",
                "Self-registration is disabled. Ask the maintenance office for an account.");

        var role = SignUpRules.ParseRole(request.Role);
        var email = (request.Email ?? string.Empty).Trim().ToLowerInvariant();
        var code = (request.UniversityCode ?? string.Empty).Trim().ToUpperInvariant();
        var university = await _db.Universities
            .FirstOrDefaultAsync(u => u.Code == code && u.IsActive, ct)
            ?? throw AppException.Validation("universityCode", "Unknown university code.");

        var exists = await _db.Users.AnyAsync(
            u => u.UniversityId == university.Id && u.Email == email && u.DeletedAt == null, ct);
        if (exists)
            throw new AppException(409, "email_taken", "An account with this email already exists.");

        PasswordRules.EnsureValid(request.Password);
        if (string.IsNullOrWhiteSpace(request.FullName))
            throw AppException.Validation("fullName", "Full name is required.");

        // Students and teachers prove membership with their university ID; community
        // members have no ID, so they must present the university's join code instead.
        var universityIdNumber = MemberIdRules.EnsureForRole(request.UniversityIdNumber, role, university.Code);
        if (universityIdNumber is null)
        {
            SignUpRules.EnsureJoinCode(university.JoinCode, request.JoinCode);
        }
        else if (await _db.Users.AnyAsync(u => u.UniversityId == university.Id
                && u.UniversityIdNumber == universityIdNumber && u.DeletedAt == null, ct))
        {
            throw AppException.Conflict("university_id_taken",
                "That university ID already has an account. Sign in instead or contact the maintenance office.");
        }

        var now = DateTime.UtcNow;
        var user = new User
        {
            Id = Guid.NewGuid(),
            UniversityId = university.Id,
            FullName = request.FullName.Trim(),
            Email = email,
            UniversityIdNumber = universityIdNumber,
            PasswordHash = _hasher.Hash(request.Password!),
            ApprovalStatus = ApprovalStatus.Pending,
            CreatedAt = now,
            UpdatedAt = now,
            Roles = new List<UserRole>
            {
                new() { UserId = Guid.Empty, RoleId = AdminRules.RoleId(role), GrantedAt = now }
            }
        };

        foreach (var granted in user.Roles) granted.UserId = user.Id;

        _db.Users.Add(user);
        await _db.SaveChangesAsync(ct);

        return new RegisterResponse(
            ApprovalStatus.Pending.ToString(),
            SignUpRules.PendingMessage(role));
    }
}

public sealed class ForgotPasswordHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ITokenService _tokens;
    private readonly IdentityOptions _options;

    public ForgotPasswordHandler(IUniFixDbContext db, ITokenService tokens, IOptions<IdentityOptions> options)
    {
        _db = db;
        _tokens = tokens;
        _options = options.Value;
    }

    public async Task<ForgotPasswordResponse> HandleAsync(ForgotPasswordRequest request, CancellationToken ct)
    {
        var email = (request.Email ?? string.Empty).Trim().ToLowerInvariant();
        var code = string.IsNullOrWhiteSpace(request.UniversityCode)
            ? null
            : request.UniversityCode.Trim().ToUpperInvariant();

        var query = _db.Users.Where(u => u.Email == email && u.DeletedAt == null && u.IsActive);
        if (code is not null)
            query = query.Where(u => u.University!.Code == code);

        var users = await query.ToListAsync(ct);

        // Always respond the same way: never disclose whether an account exists.
        // An ambiguous email (the same address in two tenants) sends nothing.
        if (users.Count != 1)
            return new ForgotPasswordResponse(null);

        var now = DateTime.UtcNow;
        var token = Hashing.Base64Url(RandomNumberGenerator.GetBytes(32));
        _db.PasswordResetTokens.Add(new PasswordResetToken
        {
            Id = Guid.NewGuid(),
            UserId = users[0].Id,
            TokenHash = Hashing.Sha256(token),
            ExpiresAt = now.AddMinutes(_options.ResetTokenMinutes),
            CreatedAt = now
        });
        await _db.SaveChangesAsync(ct);

        return new ForgotPasswordResponse(
            _options.ReturnResetTokenInResponse ? token : null);
    }
}

public sealed class ResetPasswordHandler
{
    private readonly IUniFixDbContext _db;
    private readonly IPasswordHasher _hasher;
    private readonly ITokenService _tokens;

    public ResetPasswordHandler(IUniFixDbContext db, IPasswordHasher hasher, ITokenService tokens)
    {
        _db = db;
        _hasher = hasher;
        _tokens = tokens;
    }

    public async Task HandleAsync(ResetPasswordRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.Token))
            throw AppException.Validation("token", "A reset token is required.");

        var hash = _tokens.HashRefreshToken(request.Token);
        var now = DateTime.UtcNow;
        var reset = await _db.PasswordResetTokens
            .FirstOrDefaultAsync(t => t.TokenHash == hash && t.UsedAt == null && t.ExpiresAt > now, ct)
            ?? throw new AppException(422, "invalid_reset_token",
                "This reset link is invalid or has expired.");

        PasswordRules.EnsureValid(request.NewPassword);

        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == reset.UserId, ct)
            ?? throw new AppException(422, "invalid_reset_token", "This reset link is invalid.");

        user.PasswordHash = _hasher.Hash(request.NewPassword!);
        user.MustChangePassword = false;
        user.FailedLoginCount = 0;
        user.LockedUntil = null;
        user.UpdatedAt = now;
        reset.UsedAt = now;

        var activeSessions = await _db.RefreshTokens
            .Where(t => t.UserId == user.Id && t.RevokedAt == null)
            .ToListAsync(ct);
        foreach (var session in activeSessions) session.RevokedAt = now;

        await _db.SaveChangesAsync(ct);
    }
}

public sealed class ChangePasswordHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IPasswordHasher _hasher;

    public ChangePasswordHandler(IUniFixDbContext db, ICurrentUser current, IPasswordHasher hasher)
    {
        _db = db;
        _current = current;
        _hasher = hasher;
    }

    public async Task HandleAsync(ChangePasswordRequest request, CancellationToken ct)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == _current.UserId, ct)
            ?? throw AppException.NotFound("user_not_found", "User not found.");

        if (!_hasher.Verify(request.CurrentPassword ?? string.Empty, user.PasswordHash))
            throw new AppException(422, "invalid_password", "The current password is incorrect.");

        PasswordRules.EnsureValid(request.NewPassword);

        var now = DateTime.UtcNow;
        user.PasswordHash = _hasher.Hash(request.NewPassword!);
        user.MustChangePassword = false;
        user.UpdatedAt = now;

        var activeSessions = await _db.RefreshTokens
            .Where(t => t.UserId == user.Id && t.RevokedAt == null)
            .ToListAsync(ct);
        foreach (var session in activeSessions) session.RevokedAt = now;

        await _db.SaveChangesAsync(ct);
    }
}
