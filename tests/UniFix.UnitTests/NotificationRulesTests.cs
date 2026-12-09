using UniFix.Application.Notifications;
using UniFix.Domain;

namespace UniFix.UnitTests;

public sealed class NotificationRulesTests
{
    // $"{n:D12}" guarantees a 12-digit tail — hand-typed GUID literals miscounted zeros.
    private static Guid G(int n) => Guid.Parse($"00000000-0000-0000-0000-{n:D12}");

    private static readonly Guid ReporterId = G(101);
    private static readonly Guid TechnicianId = G(104);
    private static readonly Guid AdminId = G(102);
    private static readonly Guid OtherAdminId = G(103);

    private static Report Report(ReportStatus status) => new()
    {
        Id = G(701),
        UniversityId = G(1),
        ReferenceNumber = "WSU-2026-000001",
        ReporterId = ReporterId,
        CurrentAssigneeId = TechnicianId,
        Title = "Projector does not turn on",
        Status = status
    };

    [Fact]
    public void Resolve_notifies_reporter_and_assigned_technician()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.PendingVerification),
            ReportStatus.PendingVerification, ReportStatus.Resolved,
            AdminId, [AdminId, OtherAdminId]);

        Assert.Equal(2, planned.Count);
        var reporter = Assert.Single(planned, p => p.UserId == ReporterId);
        Assert.Equal(NotificationType.ReportResolved, reporter.Type);
        Assert.Contains("resolved", reporter.Title, StringComparison.OrdinalIgnoreCase);

        var tech = Assert.Single(planned, p => p.UserId == TechnicianId);
        Assert.Equal(NotificationType.StatusChanged, tech.Type);
        Assert.Contains("approved", tech.Title, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("WSU-2026-000001", reporter.Body);
    }

    [Fact]
    public void Reject_notifies_reporter_and_assigned_technician()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.UnderReview),
            ReportStatus.UnderReview, ReportStatus.Rejected,
            AdminId, []);

        Assert.Equal(2, planned.Count);
        Assert.Contains(planned, p => p.UserId == ReporterId && p.Type == NotificationType.ReportRejected);
        Assert.Contains(planned, p => p.UserId == TechnicianId && p.Type == NotificationType.StatusChanged);
    }

    [Fact]
    public void Return_to_work_notifies_assigned_technician_and_reporter()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.PendingVerification),
            ReportStatus.PendingVerification, ReportStatus.InProgress,
            AdminId, []);

        Assert.Equal(2, planned.Count);
        var tech = Assert.Single(planned, p => p.UserId == TechnicianId);
        Assert.Equal(NotificationType.StatusChanged, tech.Type);
        Assert.Contains("returned", tech.Title, StringComparison.OrdinalIgnoreCase);

        var reporter = Assert.Single(planned, p => p.UserId == ReporterId);
        Assert.Contains("progress", reporter.Title, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public void Assignment_status_change_notifies_reporter_and_technician()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.UnderReview),
            ReportStatus.UnderReview, ReportStatus.Assigned,
            AdminId, [AdminId]);

        Assert.Equal(2, planned.Count);
        Assert.Contains(planned, p => p.UserId == ReporterId && p.Title.Contains("assigned", StringComparison.OrdinalIgnoreCase));
        Assert.Contains(planned, p => p.UserId == TechnicianId && p.Title.Contains("assignment", StringComparison.OrdinalIgnoreCase));
    }

    [Fact]
    public void Student_reopen_notifies_admins_and_assigned_technician()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.Resolved),
            ReportStatus.Resolved, ReportStatus.Reopened,
            ReporterId, [AdminId, OtherAdminId]);

        Assert.Equal(3, planned.Count);
        Assert.DoesNotContain(planned, p => p.UserId == ReporterId);
        Assert.Contains(planned, p => p.UserId == AdminId && p.Title.Contains("re-triage", StringComparison.OrdinalIgnoreCase));
        Assert.Contains(planned, p => p.UserId == OtherAdminId);
        Assert.Contains(planned, p => p.UserId == TechnicianId && p.Title.Contains("reopened", StringComparison.OrdinalIgnoreCase));
    }

    [Fact]
    public void Supervisor_reopen_notifies_reporter_and_technician()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.Rejected),
            ReportStatus.Rejected, ReportStatus.Reopened,
            AdminId, [AdminId, OtherAdminId]);

        Assert.Equal(2, planned.Count);
        Assert.Contains(planned, p => p.UserId == ReporterId && p.Title.Contains("reopened", StringComparison.OrdinalIgnoreCase));
        Assert.Contains(planned, p => p.UserId == TechnicianId);
    }

    [Fact]
    public void Actor_never_notifies_themselves()
    {
        // Reporter’s own reopen: they are excluded even if listed as an admin.
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.Resolved),
            ReportStatus.Resolved, ReportStatus.Reopened,
            ReporterId, [ReporterId, AdminId]);

        Assert.DoesNotContain(planned, p => p.UserId == ReporterId);
        Assert.Contains(planned, p => p.UserId == AdminId);
    }

    [Fact]
    public void Progress_transitions_notify_reporter_and_technician_when_actor_is_admin()
    {
        foreach (var (from, to) in new[]
        {
            (ReportStatus.Submitted, ReportStatus.UnderReview),
            (ReportStatus.UnderReview, ReportStatus.Assigned),
            (ReportStatus.Assigned, ReportStatus.InProgress),
            (ReportStatus.OnHold, ReportStatus.InProgress),
            (ReportStatus.InProgress, ReportStatus.OnHold),
            (ReportStatus.InProgress, ReportStatus.PendingVerification),
        })
        {
            var planned = NotificationRules.ForTransition(
                Report(from), from, to, AdminId, [AdminId]);

            Assert.Contains(planned, p => p.UserId == ReporterId);
            if (to != ReportStatus.Submitted)
                Assert.Contains(planned, p => p.UserId == TechnicianId);
        }
    }

    [Fact]
    public void NeedsAdmins_is_true_only_for_student_initiated_reopen()
    {
        Assert.True(NotificationRules.NeedsAdmins(
            ReportStatus.Resolved, ReportStatus.Reopened, Report(ReportStatus.Resolved), ReporterId));
        Assert.False(NotificationRules.NeedsAdmins(
            ReportStatus.Resolved, ReportStatus.Reopened, Report(ReportStatus.Resolved), AdminId));
        Assert.False(NotificationRules.NeedsAdmins(
            ReportStatus.PendingVerification, ReportStatus.Resolved,
            Report(ReportStatus.PendingVerification), AdminId));
    }

    [Fact]
    public void Submission_notifies_all_admins_except_the_actor()
    {
        var planned = NotificationRules.ForSubmission(
            Report(ReportStatus.Submitted), ReporterId, [AdminId, OtherAdminId, ReporterId]);

        Assert.Equal(2, planned.Count);
        Assert.DoesNotContain(planned, p => p.UserId == ReporterId);
        Assert.All(planned, p => Assert.Equal(NotificationType.ReportSubmitted, p.Type));
    }

    [Fact]
    public void Feedback_notifies_assigned_technician_and_admins_except_actor()
    {
        var planned = NotificationRules.ForFeedback(
            Report(ReportStatus.Resolved), 5, ReporterId, [AdminId, OtherAdminId, TechnicianId, ReporterId]);

        Assert.Equal(3, planned.Count);
        Assert.Contains(planned, p => p.UserId == TechnicianId && p.Title.Contains("5/5"));
        Assert.Contains(planned, p => p.UserId == AdminId);
        Assert.Contains(planned, p => p.UserId == OtherAdminId);
        Assert.DoesNotContain(planned, p => p.UserId == ReporterId);
        Assert.All(planned, p => Assert.Equal(NotificationType.NewComment, p.Type));
    }
}
