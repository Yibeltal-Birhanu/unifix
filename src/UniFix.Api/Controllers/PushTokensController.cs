using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1/devices")]
[Authorize]
public sealed class PushTokensController : ControllerBase
{
    private static readonly HashSet<string> AllowedPlatforms = new(StringComparer.OrdinalIgnoreCase)
    {
        "android",
        "ios",
        "web",
    };

    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public PushTokensController(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    [HttpPost("push-token")]
    public async Task Register([FromBody] PushTokenRequest request, CancellationToken ct)
    {
        var token = (request.Token ?? string.Empty).Trim();
        var platform = (request.Platform ?? string.Empty).Trim().ToLowerInvariant();
        if (token.Length == 0)
            throw AppException.Validation("token", "A push token is required.");
        if (token.Length > 4096)
            throw AppException.Validation("token", "The push token is too long.");
        if (!AllowedPlatforms.Contains(platform))
            throw AppException.Validation("platform", "Platform must be android, ios, or web.");

        var universityId = _current.UniversityId
            ?? throw AppException.Forbidden("A university-scoped account is required.");
        var userId = _current.UserId;
        var now = DateTime.UtcNow;

        var existing = await _db.DeviceTokens
            .FirstOrDefaultAsync(d => d.Token == token, ct);
        if (existing is null)
        {
            _db.DeviceTokens.Add(new DeviceToken
            {
                Id = Guid.NewGuid(),
                UniversityId = universityId,
                UserId = userId,
                Platform = platform,
                Token = token,
                CreatedAt = now,
                UpdatedAt = now,
                LastSeenAt = now,
            });
        }
        else
        {
            existing.UniversityId = universityId;
            existing.UserId = userId;
            existing.Platform = platform;
            existing.UpdatedAt = now;
            existing.LastSeenAt = now;
            existing.RevokedAt = null;
        }

        await _db.SaveChangesAsync(ct);
    }

    [HttpDelete("push-token")]
    public async Task Remove([FromBody] PushTokenRequest request, CancellationToken ct)
    {
        var token = (request.Token ?? string.Empty).Trim();
        if (token.Length == 0)
            throw AppException.Validation("token", "A push token is required.");

        var universityId = _current.UniversityId
            ?? throw AppException.Forbidden("A university-scoped account is required.");
        var userId = _current.UserId;

        await _db.DeviceTokens
            .Where(d => d.Token == token
                && d.UserId == userId
                && d.UniversityId == universityId)
            .ExecuteDeleteAsync(ct);
    }
}
