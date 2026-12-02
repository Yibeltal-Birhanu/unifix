using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Application.Reports;
using UniFix.Domain;

namespace UniFix.UnitTests;

public sealed class WorkUpdateRuleTests
{
    private static readonly Guid WsuId = Guid.Parse("00000000-0000-0000-0000-000000000001");
    private static readonly Guid TechnicianId = Guid.NewGuid();

    [Theory]
    [InlineData(0)]
    [InlineData(-5)]
    [InlineData(1441)]
    public void Invalid_minutes_are_rejected(int minutes)
    {
        var ex = Assert.Throws<AppException>(() => WorkUpdateRules.ValidateMinutes(minutes));
        Assert.Equal(422, ex.StatusCode);
        Assert.Equal("validation_failed", ex.Code);
        Assert.Contains("minutes", ex.Errors!.Keys);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(720)]
    [InlineData(1440)]
    public void Valid_minutes_are_accepted(int minutes) =>
        Assert.Equal(minutes, WorkUpdateRules.ValidateMinutes(minutes));

    [Fact]
    public void Blank_and_oversized_notes_are_rejected()
    {
        Assert.Throws<AppException>(() => WorkUpdateRules.ValidateDescription("   "));
        Assert.Throws<AppException>(() => WorkUpdateRules.ValidateDescription(new string('x', 2001)));
    }

    [Fact]
    public void Notes_are_trimmed()
    {
        Assert.Equal("Replaced the fuse", WorkUpdateRules.ValidateDescription("  Replaced the fuse  "));
    }

    [Fact]
    public void Student_cannot_add_work_updates()
    {
        var student = new TestUser(Guid.NewGuid(), WsuId, RoleName.Student);

        var ex = Assert.Throws<AppException>(() => WorkUpdateRules.EnsureCanWrite(
            student,
            Report(ReportStatus.InProgress, TechnicianId),
            Assignment(TechnicianId)));

        Assert.Equal(403, ex.StatusCode);
    }

    [Fact]
    public void Technician_cannot_add_updates_to_another_technicians_task()
    {
        var other = new TestUser(Guid.NewGuid(), WsuId, RoleName.Technician);

        var ex = Assert.Throws<AppException>(() => WorkUpdateRules.EnsureCanWrite(
            other,
            Report(ReportStatus.InProgress, TechnicianId),
            Assignment(TechnicianId)));

        Assert.Equal(403, ex.StatusCode);
        Assert.Contains("not assigned to you", ex.Message);
    }

    [Fact]
    public void Task_must_be_accepted_before_work_updates()
    {
        var technician = new TestUser(TechnicianId, WsuId, RoleName.Technician);

        var ex = Assert.Throws<AppException>(() => WorkUpdateRules.EnsureCanWrite(
            technician,
            Report(ReportStatus.Assigned, TechnicianId),
            Assignment(TechnicianId)));

        Assert.Equal(409, ex.StatusCode);
        Assert.Equal("invalid_status", ex.Code);
    }

    [Theory]
    [InlineData(ReportStatus.InProgress)]
    [InlineData(ReportStatus.OnHold)]
    public void Assigned_technician_can_log_while_working(ReportStatus status)
    {
        var technician = new TestUser(TechnicianId, WsuId, RoleName.Technician);

        WorkUpdateRules.EnsureCanWrite(
            technician,
            Report(status, TechnicianId),
            Assignment(TechnicianId));
    }

    [Fact]
    public void Students_cannot_read_internal_work_notes()
    {
        var student = new TestUser(Guid.NewGuid(), WsuId, RoleName.Student);

        var ex = Assert.Throws<AppException>(() => WorkUpdateRules.EnsureCanRead(
            student, Report(ReportStatus.InProgress, TechnicianId)));
        Assert.Equal(403, ex.StatusCode);
    }

    [Fact]
    public void Another_technicians_work_log_looks_missing()
    {
        var otherTech = new TestUser(Guid.NewGuid(), WsuId, RoleName.Technician);

        var ex = Assert.Throws<AppException>(() => WorkUpdateRules.EnsureCanRead(
            otherTech, Report(ReportStatus.InProgress, TechnicianId)));
        Assert.Equal(404, ex.StatusCode);
        Assert.Equal("report_not_found", ex.Code);
    }

    private static Report Report(ReportStatus status, Guid assigneeId) => new()
    {
        Id = Guid.NewGuid(),
        UniversityId = WsuId,
        Status = status,
        CurrentAssigneeId = assigneeId
    };

    private static Assignment Assignment(Guid technicianId, bool isActive = true) => new()
    {
        Id = Guid.NewGuid(),
        UniversityId = WsuId,
        TechnicianId = technicianId,
        IsActive = isActive
    };

    private sealed class TestUser : ICurrentUser
    {
        public TestUser(Guid userId, Guid universityId, params RoleName[] roles)
        {
            UserId = userId;
            UniversityId = universityId;
            Roles = roles;
        }

        public Guid UserId { get; }
        public Guid? UniversityId { get; }
        public IReadOnlyList<RoleName> Roles { get; }
        public bool IsInRole(RoleName role) => Roles.Contains(role);
    }
}
