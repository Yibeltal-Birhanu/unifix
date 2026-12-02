using UniFix.Application.Abstractions;
using UniFix.Application.Reports;
using UniFix.Domain;
using Xunit;

namespace UniFix.UnitTests;

/// <summary>
/// Week 6 Slice 1: the verification queue is a forced PendingVerification view and
/// only an admin may decide a submitted job. These guards sit in front of the single
/// authoritative status handler; they do not replace it.
/// </summary>
public class VerificationRuleTests
{
    [Fact]
    public void Queue_is_forced_to_pending_verification()
    {
        Assert.Equal("PendingVerification", VerificationRules.QueueStatus);
        Assert.Equal(ReportStatus.PendingVerification,
            Enum.Parse<ReportStatus>(VerificationRules.QueueStatus));
    }

    [Theory]
    [InlineData(RoleName.Admin)]
    [InlineData(RoleName.Admin, RoleName.Technician)]
    public void Admins_can_decide_verification(params RoleName[] roles)
    {
        Assert.True(VerificationRules.CanDecide(new TestUser(roles)));
    }

    [Theory]
    [InlineData(RoleName.Technician)]
    [InlineData(RoleName.Student)]
    [InlineData(RoleName.SuperAdmin)]
    public void Non_admins_cannot_decide_verification(params RoleName[] roles)
    {
        Assert.False(VerificationRules.CanDecide(new TestUser(roles)));
    }

    [Theory]
    [InlineData(ReportStatus.Resolved, false)]
    [InlineData(ReportStatus.InProgress, true)]
    [InlineData(ReportStatus.OnHold, false)]
    public void Only_returning_work_to_in_progress_requires_a_reason(
        ReportStatus target, bool expected)
    {
        Assert.Equal(expected, VerificationRules.RequiresReason(target));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    public void Blank_return_reason_is_rejected(string? note)
    {
        Assert.Null(VerificationRules.Reason(note));
    }

    [Fact]
    public void Return_reason_is_trimmed_before_it_reaches_history()
    {
        Assert.Equal("Needs a second coat", VerificationRules.Reason("  Needs a second coat  "));
    }

    [Theory]
    [InlineData(ReportStatus.PendingVerification, true)]
    [InlineData(ReportStatus.Assigned, false)]
    [InlineData(ReportStatus.InProgress, false)]
    [InlineData(ReportStatus.OnHold, false)]
    [InlineData(ReportStatus.Resolved, false)]
    [InlineData(ReportStatus.Reopened, false)]
    [InlineData(ReportStatus.Submitted, false)]
    public void Only_awaiting_verification_reports_can_be_verified(
        ReportStatus status, bool expected)
    {
        Assert.Equal(expected, VerificationRules.IsAwaitingVerification(status));
    }

    [Theory]
    [InlineData(ReportStatus.Resolved)]
    [InlineData(ReportStatus.InProgress)]
    public void Verification_actions_stay_inside_the_existing_status_machine(ReportStatus target)
    {
        Assert.True(StatusMachine.IsAllowed(ReportStatus.PendingVerification, target));
    }

    [Fact]
    public void Verification_does_not_add_a_direct_resolve_edge()
    {
        Assert.False(StatusMachine.IsAllowed(ReportStatus.InProgress, ReportStatus.Resolved));
        Assert.False(StatusMachine.IsAllowed(ReportStatus.Assigned, ReportStatus.Resolved));
        Assert.False(StatusMachine.IsAllowed(ReportStatus.Resolved, ReportStatus.InProgress));
    }

    private sealed class TestUser : ICurrentUser
    {
        public TestUser(params RoleName[] roles) => Roles = roles;

        public Guid UserId { get; } = Guid.NewGuid();
        public Guid? UniversityId { get; } = Guid.Parse("00000000-0000-0000-0000-000000000001");
        public IReadOnlyList<RoleName> Roles { get; }
        public bool IsInRole(RoleName role) => Roles.Contains(role);
    }
}
