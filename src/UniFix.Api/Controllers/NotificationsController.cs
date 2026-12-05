using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Notifications;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1/notifications")]
[Authorize]
public sealed class NotificationsController : ControllerBase
{
    private readonly GetNotificationsHandler _list;
    private readonly GetUnreadCountHandler _unread;
    private readonly MarkNotificationReadHandler _markRead;
    private readonly MarkAllNotificationsReadHandler _markAllRead;

    public NotificationsController(
        GetNotificationsHandler list,
        GetUnreadCountHandler unread,
        MarkNotificationReadHandler markRead,
        MarkAllNotificationsReadHandler markAllRead)
    {
        _list = list;
        _unread = unread;
        _markRead = markRead;
        _markAllRead = markAllRead;
    }

    /// <summary>The signed-in user's inbox, newest first, cursor paginated.</summary>
    [HttpGet]
    public Task<PagedResult<NotificationDto>> List(
        [FromQuery] string? cursor,
        [FromQuery] int limit,
        CancellationToken ct) =>
        _list.HandleAsync(cursor, limit, ct);

    /// <summary>Badge count for the alerts tab.</summary>
    [HttpGet("unread-count")]
    public async Task<UnreadCountDto> UnreadCount(CancellationToken ct) =>
        new(await _unread.HandleAsync(ct));

    /// <summary>Marks one notification read; returns the remaining unread count.</summary>
    [HttpPost("{id:guid}/read")]
    public async Task<UnreadCountDto> MarkRead(Guid id, CancellationToken ct) =>
        new(await _markRead.HandleAsync(id, ct));

    /// <summary>Marks the whole inbox read.</summary>
    [HttpPost("read-all")]
    public async Task<UnreadCountDto> MarkAllRead(CancellationToken ct) =>
        new(await _markAllRead.HandleAsync(ct));
}
