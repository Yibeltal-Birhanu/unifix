using System.Text;
using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Notifications;

/// <summary>
/// Keyset cursor over (created_at desc, id desc) for the inbox. Same encoding as the
/// report list cursor so clients treat every paged endpoint identically.
/// </summary>
public static class NotificationCursor
{
    public static string Encode(DateTime createdAt, Guid id) =>
        Hashing.Base64Url(Encoding.UTF8.GetBytes(
            $"{createdAt.ToUniversalTime().Ticks}|{id:N}"));

    public static (DateTime CreatedAt, Guid Id)? Decode(string? cursor)
    {
        if (string.IsNullOrWhiteSpace(cursor)) return null;
        try
        {
            var padded = cursor.Replace('-', '+').Replace('_', '/');
            padded = padded.PadRight(padded.Length + (4 - padded.Length % 4) % 4, '=');
            var parts = Encoding.UTF8.GetString(Convert.FromBase64String(padded)).Split('|');
            if (parts.Length != 2 || !long.TryParse(parts[0], out var ticks) ||
                !Guid.TryParseExact(parts[1], "N", out var id))
            {
                return null;
            }

            return (new DateTime(ticks, DateTimeKind.Utc), id);
        }
        catch (FormatException)
        {
            return null;
        }
    }
}

/// <summary>The signed-in user's inbox. Scoped by user id, never by caller-supplied filter.</summary>
public sealed class GetNotificationsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetNotificationsHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<PagedResult<NotificationDto>> HandleAsync(
        string? cursor, int limit, CancellationToken ct)
    {
        limit = Math.Clamp(limit <= 0 ? 25 : limit, 1, 100);

        var query = _db.Notifications.AsNoTracking()
            .Where(n => n.UserId == _current.UserId);

        if (NotificationCursor.Decode(cursor) is { } key)
        {
            query = query.Where(n =>
                n.CreatedAt < key.CreatedAt ||
                (n.CreatedAt == key.CreatedAt && n.Id.CompareTo(key.Id) < 0));
        }

        var rows = await query
            .OrderByDescending(n => n.CreatedAt)
            .ThenByDescending(n => n.Id)
            .Take(limit + 1)
            .Select(n => new
            {
                n.Id,
                n.Type,
                n.Title,
                n.Body,
                n.ReportId,
                ReportReference = n.Report == null ? null : n.Report.ReferenceNumber,
                n.IsRead,
                n.CreatedAt
            })
            .ToListAsync(ct);

        var pageRows = rows.Take(limit).ToList();
        var items = pageRows.Select(n => new NotificationDto(
            n.Id,
            n.Type.ToString(),
            n.Title,
            n.Body,
            n.ReportId,
            n.ReportReference,
            n.IsRead,
            n.CreatedAt)).ToList();

        string? next = rows.Count > limit && pageRows.Count > 0
            ? NotificationCursor.Encode(pageRows[^1].CreatedAt, pageRows[^1].Id)
            : null;

        var total = await _db.Notifications.AsNoTracking()
            .CountAsync(n => n.UserId == _current.UserId, ct);

        return new PagedResult<NotificationDto>(items, next, total);
    }
}

public sealed class GetUnreadCountHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetUnreadCountHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public Task<int> HandleAsync(CancellationToken ct) =>
        _db.Notifications.AsNoTracking()
            .CountAsync(n => n.UserId == _current.UserId && !n.IsRead, ct);
}

/// <summary>
/// Marks one inbox row read. A row belonging to another user is a 404, not a 403,
/// so notification ids cannot be probed across accounts.
/// </summary>
public sealed class MarkNotificationReadHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public MarkNotificationReadHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<int> HandleAsync(Guid id, CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        var updated = await _db.Notifications
            .Where(n => n.Id == id && n.UserId == _current.UserId && !n.IsRead)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(n => n.IsRead, true)
                .SetProperty(n => n.ReadAt, now), ct);

        if (updated == 0)
        {
            var exists = await _db.Notifications.AsNoTracking()
                .AnyAsync(n => n.Id == id && n.UserId == _current.UserId, ct);
            if (!exists)
                throw AppException.NotFound("notification_not_found", "Notification not found.");
        }

        return await _db.Notifications.AsNoTracking()
            .CountAsync(n => n.UserId == _current.UserId && !n.IsRead, ct);
    }
}

public sealed class MarkAllNotificationsReadHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public MarkAllNotificationsReadHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<int> HandleAsync(CancellationToken ct)
    {
        var now = DateTime.UtcNow;
        await _db.Notifications
            .Where(n => n.UserId == _current.UserId && !n.IsRead)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(n => n.IsRead, true)
                .SetProperty(n => n.ReadAt, now), ct);

        return 0;
    }
}
