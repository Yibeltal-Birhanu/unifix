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
    public void Resolve_notifies_the_reporter_only()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.PendingVerification),
            ReportStatus.PendingVerification, ReportStatus.Resolved,
            AdminId, [AdminId, OtherAdminId]);

        var item = Assert.Single(planned);
        Assert.Equal(ReporterId, item.UserId);
        Assert.Equal(NotificationType.ReportResolved, item.Type);
        Assert.Contains("WSU-2026-000001", item.Body);
    }

    [Fact]
    public void Reject_notifies_the_reporter()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.UnderReview),
            ReportStatus.UnderReview, ReportStatus.Rejected,
            AdminId, []);

        var item = Assert.Single(planned);
        Assert.Equal(ReporterId, item.UserId);
        Assert.Equal(NotificationType.ReportRejected, item.Type);
    }

    [Fact]
    public void Return_to_work_notifies_the_assigned_technician_not_the_admin()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.PendingVerification),
            ReportStatus.PendingVerification, ReportStatus.InProgress,
            AdminId, []);

        var item = Assert.Single(planned);
        Assert.Equal(TechnicianId, item.UserId);
        Assert.Equal(NotificationType.StatusChanged, item.Type);
    }

    [Fact]
    public void Student_reopen_fans_out_to_admins_and_skips_the_reporter()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.Resolved),
            ReportStatus.Resolved, ReportStatus.Reopened,
            ReporterId, [AdminId, OtherAdminId]);

        Assert.Equal(2, planned.Count);
        Assert.All(planned, p => Assert.Equal(NotificationType.StatusChanged, p.Type));
        Assert.DoesNotContain(planned, p => p.UserId == ReporterId);
        Assert.Contains(planned, p => p.UserId == AdminId);
        Assert.Contains(planned, p => p.UserId == OtherAdminId);
    }

    [Fact]
    public void Supervisor_reopen_notifies_the_reporter_not_the_admin_group()
    {
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.Rejected),
            ReportStatus.Rejected, ReportStatus.Reopened,
            AdminId, [AdminId, OtherAdminId]);

        var item = Assert.Single(planned);
        Assert.Equal(ReporterId, item.UserId);
    }

    [Fact]
    public void Actor_never_notifies_themselves()
    {
        // Reporter's own reopen: they are excluded even if listed as an admin.
        var planned = NotificationRules.ForTransition(
            Report(ReportStatus.Resolved),
            ReportStatus.Resolved, ReportStatus.Reopened,
            ReporterId, [ReporterId, AdminId]);

        Assert.Single(planned);
        Assert.Equal(AdminId, planned[0].UserId);
    }

    [Fact]
    public void Ordinary_transitions_notify_nobody()
    {
        foreach (var (from, to) in new[]
        {
            (ReportStatus.Submitted, ReportStatus.UnderReview),
            (ReportStatus.UnderReview, ReportStatus.Assigned),
            (ReportStatus.Assigned, ReportStatus.InProgress),
            (ReportStatus.OnHold, ReportStatus.InProgress),
            (ReportStatus.PendingVerification, ReportStatus.OnHold)
        })
        {
            var planned = NotificationRules.ForTransition(
                Report(from), from, to, AdminId, [AdminId]);
            Assert.Empty(planned);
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
