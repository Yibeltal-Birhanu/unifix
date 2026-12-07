using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Domain;

namespace UniFix.Application.Notifications;

/// <summary>
/// Pure "who needs to know" rules for workflow notifications. The admin id list is an
/// input so the decision stays testable without a database; handlers call
/// <see cref="NotificationFanout.AdminIdsAsync"/> only when <see cref="NeedsAdmins"/>
/// says the fan-out can matter. Recipients never include the actor.
/// </summary>
public static class NotificationRules
{
    public sealed record Planned(Guid UserId, NotificationType Type, string Title, string Body);

    /// <summary>True when the transition's recipients include the admin group.</summary>
    public static bool NeedsAdmins(ReportStatus from, ReportStatus to, Report report, Guid actorId) =>
        to == ReportStatus.Reopened && report.ReporterId == actorId;

    public static IReadOnlyList<Planned> ForTransition(
        Report report,
        ReportStatus from,
        ReportStatus to,
        Guid actorId,
        IReadOnlyCollection<Guid> adminIds)
    {
        var body = $"{report.ReferenceNumber}: {report.Title}";
        var planned = new List<Planned>();

        void Notify(Guid? userId, NotificationType type, string title)
        {
            if (userId is not { } id || id == actorId) return;
            planned.Add(new Planned(id, type, title, body));
        }

        switch (to)
        {
            case ReportStatus.Resolved:
                Notify(report.ReporterId, NotificationType.ReportResolved, "Your report was resolved");
                break;
            case ReportStatus.Rejected:
                Notify(report.ReporterId, NotificationType.ReportRejected, "Your report was rejected");
                break;
            case ReportStatus.Reopened when report.ReporterId == actorId:
                // The student reopened their own resolved report: admins re-triage it.
                foreach (var adminId in adminIds)
                    Notify(adminId, NotificationType.StatusChanged,
                        "A report was reopened and needs re-triage");
                break;
            case ReportStatus.Reopened:
                // A supervisor reopened a rejected report: tell the reporter.
                Notify(report.ReporterId, NotificationType.StatusChanged, "Your report was reopened");
                break;
            case ReportStatus.InProgress when from == ReportStatus.PendingVerification:
                // Verification sent the work back to the technician who submitted it.
                Notify(report.CurrentAssigneeId, NotificationType.StatusChanged,
                    "Work was returned for rework");
                break;
        }

        return planned;
    }

    public static IReadOnlyList<Planned> ForSubmission(
        Report report, Guid actorId, IReadOnlyCollection<Guid> adminIds)
    {
        var body = $"{report.ReferenceNumber}: {report.Title}";
        return adminIds
            .Where(id => id != actorId)
            .Select(id => new Planned(id, NotificationType.ReportSubmitted,
                "New report submitted", body))
            .ToList();
    }

    public static IReadOnlyList<Planned> ForFeedback(
        Report report, int rating, Guid actorId, IReadOnlyCollection<Guid> adminIds)
    {
        var body = $"{report.ReferenceNumber}: {report.Title} ({rating}/5)";
        var title = $"Student verified fix ({rating}/5)";
        var planned = new List<Planned>();

        if (report.CurrentAssigneeId is { } technicianId && technicianId != actorId)
        {
            planned.Add(new Planned(technicianId, NotificationType.NewComment, title, body));
        }

        foreach (var adminId in adminIds)
        {
            if (adminId == actorId || adminId == report.CurrentAssigneeId) continue;
            planned.Add(new Planned(adminId, NotificationType.NewComment, title, body));
        }

        return planned;
    }
}

public sealed record PushMessage(
    string Token,
    string Title,
    string Body,
    IReadOnlyDictionary<string, string> Data);

public interface IPushSender
{
    bool IsConfigured { get; }
    Task SendAsync(PushMessage message, CancellationToken ct);
}

/// <summary>FCM token is no longer valid for this app/device.</summary>
public sealed class PushTokenInvalidException : Exception
{
    public PushTokenInvalidException()
        : base("FCM registration token is invalid or unregistered.")
    {
    }
}

/// <summary>Materialises planned notifications as inbox rows.</summary>
public static class NotificationFanout
{
    /// <summary>Active, non-deleted admins of one university.</summary>
    public static async Task<IReadOnlyList<Guid>> AdminIdsAsync(
        IUniFixDbContext db, Guid universityId, CancellationToken ct) =>
        await db.Users
            .Where(u => u.UniversityId == universityId
                && u.IsActive && u.DeletedAt == null
                && u.Roles.Any(r => r.Role.Name == RoleName.Admin))
            .Select(u => u.Id)
            .ToListAsync(ct);

    public static void Add(
        IUniFixDbContext db, Report report, NotificationRules.Planned planned, DateTime now)
    {
        var notificationId = Guid.NewGuid();
        db.Notifications.Add(new Notification
        {
            Id = notificationId,
            UniversityId = report.UniversityId,
            UserId = planned.UserId,
            ReportId = report.Id,
            Type = planned.Type,
            Title = planned.Title,
            Body = planned.Body,
            CreatedAt = now
        });
        db.NotificationOutbox.Add(new NotificationOutbox
        {
            NotificationId = notificationId,
            Channel = "Push",
            Status = "Pending",
            NextAttemptAt = now
        });
    }
}
