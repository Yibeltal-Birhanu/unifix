using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Auth;

public sealed class LoginHandler
{
    private readonly IUniFixDbContext _db;
    private readonly IPasswordHasher _hasher;
    private readonly ITokenService _tokens;
    private readonly IdentityOptions _options;

    public LoginHandler(
        IUniFixDbContext db,
        IPasswordHasher hasher,
        ITokenService tokens,
        IOptions<IdentityOptions> options)
    {
        _db = db;
        _hasher = hasher;
        _tokens = tokens;
        _options = options.Value;
    }

    public async Task<AuthResponse> HandleAsync(LoginRequest request, CancellationToken ct)
    {
        var identifier = !string.IsNullOrWhiteSpace(request.Identifier)
            ? request.Identifier.Trim()
            : (request.Email ?? string.Empty).Trim();
        var password = request.Password ?? string.Empty;

        var user = await FindAsync(identifier, ct);

        // Unknown identifier and wrong password return the same error. (A constant-time dummy
        // verify is deliberately not used here; the login rate limiter covers enumeration.)
        if (user is null)
            throw InvalidCredentials();

        var now = DateTime.UtcNow;
        if (LockoutRules.IsLocked(user, now))
            throw new AppException(423, "account_locked",
                "This account is temporarily locked. Try again later or contact the administrator.");

        if (!user.IsActive || !_hasher.Verify(password, user.PasswordHash))
        {
            // Only count wrong passwords for active accounts. Inactive accounts and
            // unknown identifiers keep the same generic error without mutating state.
            if (user.IsActive)
            {
                user.FailedLoginCount++;
                if (LockoutRules.ShouldLock(user.FailedLoginCount, _options.MaxFailedLogins))
                {
                    user.FailedLoginCount = 0;
                    user.LockedUntil = LockoutRules.LockUntil(now, _options.LockoutMinutes);
                }
                await _db.SaveChangesAsync(ct);
            }
            throw InvalidCredentials();
        }

        // Admission gate. Checked only after the password is verified so an outsider
        // cannot use the status message to discover that an account exists.
        if (user.ApprovalStatus == ApprovalStatus.Pending)
            throw new AppException(403, "account_pending_approval",
                "Your request was sent to the university maintenance office. You can sign in once it has been approved.");
        if (user.ApprovalStatus == ApprovalStatus.Rejected)
            throw new AppException(403, "account_rejected",
                "This sign-up request was declined. Contact the maintenance office for help.");

        user.FailedLoginCount = 0;
        user.LockedUntil = null;
        user.LastLoginAt = now;

        var roles = user.Roles.Select(r => r.Role.Name).Distinct().ToList();
        var (refresh, refreshHash) = _tokens.CreateRefreshToken();

        _db.RefreshTokens.Add(new RefreshToken
        {
            Id = Guid.NewGuid(),
            UserId = user.Id,
            TokenHash = refreshHash,
            ExpiresAt = now.AddDays(_tokens.RefreshTokenDays),
            CreatedAt = now
        });

        await _db.SaveChangesAsync(ct);

        return new AuthResponse(
            _tokens.CreateAccessToken(user, roles, now),
            _tokens.AccessTokenSeconds,
            refresh,
            ToDto(user, roles));
    }

    private static AppException InvalidCredentials() =>
        new(401, "invalid_credentials", "University ID, email or password is incorrect.");

    /// <summary>Resolves the account for a sign-in identifier: an email address, or a
    /// membership number whose embedded university code scopes the lookup.</summary>
    private async Task<User?> FindAsync(string identifier, CancellationToken ct)
    {
        var query = _db.Users
            .Include(u => u.University)
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .Where(u => u.DeletedAt == null);

        if (MemberIdRules.LooksLikeId(identifier))
        {
            if (!MemberIdRules.TryParse(identifier, out var id))
                return null;

            // The university code inside the number scopes the lookup, so the same
            // serial issued by two universities never resolves to the wrong account.
            return await query.FirstOrDefaultAsync(
                u => u.UniversityIdNumber == id.Number && u.University!.Code == id.UniversityCode, ct);
        }

        return await query.FirstOrDefaultAsync(u => u.Email == identifier, ct);
    }

    internal static UserDto ToDto(User user, IReadOnlyList<RoleName> roles) =>
        new(user.Id, user.FullName, user.Email, roles.Select(r => r.ToString()).ToList(),
            user.University is null
                ? null
                : new UniversityRefDto(user.University.Id, user.University.Name, user.University.Code));
}

public sealed class RefreshHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ITokenService _tokens;

    public RefreshHandler(IUniFixDbContext db, ITokenService tokens)
    {
        _db = db;
        _tokens = tokens;
    }

    public async Task<AuthResponse> HandleAsync(RefreshRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.RefreshToken))
            throw new AppException(401, "invalid_refresh_token", "A refresh token is required.");

        var now = DateTime.UtcNow;
        var hash = _tokens.HashRefreshToken(request.RefreshToken);

        var current = await _db.RefreshTokens
            .Include(t => t.User).ThenInclude(u => u.University)
            .Include(t => t.User).ThenInclude(u => u.Roles).ThenInclude(r => r.Role)
            .FirstOrDefaultAsync(t => t.TokenHash == hash, ct);

        if (current is null || current.RevokedAt is not null || current.ExpiresAt <= now || !current.User.IsActive)
            throw new AppException(401, "invalid_refresh_token", "This session has expired. Please sign in again.");

        var roles = current.User.Roles.Select(r => r.Role.Name).Distinct().ToList();
        var (refresh, refreshHash) = _tokens.CreateRefreshToken();
        var nextId = Guid.NewGuid();

        // Insert the replacement first: refresh_tokens.replaced_by is a self-FK, and a
        // single SaveChanges can issue the UPDATE before the INSERT. Two saves keep the
        // old token valid if the insert fails, instead of revoking a live session.
        _db.RefreshTokens.Add(new RefreshToken
        {
            Id = nextId,
            UserId = current.UserId,
            TokenHash = refreshHash,
            ExpiresAt = now.AddDays(_tokens.RefreshTokenDays),
            CreatedAt = now
        });
        await _db.SaveChangesAsync(ct);

        current.RevokedAt = now;
        current.ReplacedBy = nextId;
        await _db.SaveChangesAsync(ct);

        return new AuthResponse(
            _tokens.CreateAccessToken(current.User, roles, now),
            _tokens.AccessTokenSeconds,
            refresh,
            LoginHandler.ToDto(current.User, roles));
    }
}

public sealed class LogoutHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ITokenService _tokens;

    public LogoutHandler(IUniFixDbContext db, ITokenService tokens)
    {
        _db = db;
        _tokens = tokens;
    }

    public async Task HandleAsync(LogoutRequest request, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.RefreshToken)) return;

        var hash = _tokens.HashRefreshToken(request.RefreshToken);
        var token = await _db.RefreshTokens.FirstOrDefaultAsync(t => t.TokenHash == hash, ct);
        if (token is null || token.RevokedAt is not null) return;

        token.RevokedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync(ct);
    }
}

public sealed class GetMeHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetMeHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<UserDto> HandleAsync(CancellationToken ct)
    {
        var user = await _db.Users
            .Include(u => u.University)
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .FirstOrDefaultAsync(u => u.Id == _current.UserId && u.DeletedAt == null, ct)
            ?? throw AppException.NotFound("user_not_found", "User not found.");

        return LoginHandler.ToDto(user, user.Roles.Select(r => r.Role.Name).Distinct().ToList());
    }
}
