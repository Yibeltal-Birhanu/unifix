using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Application.Notifications;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Reports;

/// <summary>
/// The single authoritative status machine. Every transition is validated here; the API
/// never trusts a client-supplied target status. See docs/domain-model.md §2.4.
/// </summary>
public static class StatusMachine
{
    private static readonly Dictionary<ReportStatus, ReportStatus[]> Allowed = new()
    {
        [ReportStatus.Submitted] = [ReportStatus.UnderReview, ReportStatus.Rejected, ReportStatus.Withdrawn],
        [ReportStatus.UnderReview] = [ReportStatus.Assigned, ReportStatus.Rejected, ReportStatus.Withdrawn],
        [ReportStatus.Assigned] = [ReportStatus.InProgress, ReportStatus.UnderReview, ReportStatus.OnHold, ReportStatus.Rejected],
        [ReportStatus.InProgress] = [ReportStatus.PendingVerification, ReportStatus.OnHold, ReportStatus.UnderReview],
        [ReportStatus.PendingVerification] = [ReportStatus.Resolved, ReportStatus.InProgress, ReportStatus.OnHold],
        [ReportStatus.OnHold] = [ReportStatus.InProgress, ReportStatus.Assigned, ReportStatus.Rejected],
        [ReportStatus.Resolved] = [ReportStatus.Reopened],
        [ReportStatus.Reopened] = [ReportStatus.UnderReview, ReportStatus.Assigned],
        [ReportStatus.Rejected] = [ReportStatus.Reopened],
        [ReportStatus.Withdrawn] = Array.Empty<ReportStatus>()
    };

    public static IReadOnlyList<ReportStatus> Next(ReportStatus status) =>
        Allowed.TryGetValue(status, out var next) ? next : Array.Empty<ReportStatus>();

    public static bool IsAllowed(ReportStatus from, ReportStatus to) => Next(from).Contains(to);
}

/// <summary>
/// Completion evidence must be a real Completion photo uploaded by this technician
/// against this report. Keeping the rule pure makes the "another report/technician"
/// rejection easy to pin down in tests.
/// </summary>
public static class EvidenceRules
{
    public static IReadOnlyList<Guid> Validate(
        IReadOnlyList<Guid>? requested,
        IReadOnlyList<ReportMedia> completionMedia,
        Guid uploaderId)
    {
        var candidates = completionMedia.Where(m => m.UploadedById == uploaderId).ToList();
        var ids = (requested ?? Array.Empty<Guid>())
            .Where(id => id != Guid.Empty)
            .Distinct()
            .ToList();

        if (ids.Count == 0)
        {
            if (candidates.Count == 0)
                throw NoEvidence();
            return candidates.Select(m => m.Id).ToList();
        }

        var byId = candidates.ToDictionary(m => m.Id);
        var missing = ids.Where(id => !byId.ContainsKey(id)).ToList();
        if (missing.Count > 0)
            throw AppException.Validation("evidenceMediaIds",
                "Completion evidence must be a Completion photo you uploaded for this task.");

        return ids;
    }

    private static AppException NoEvidence() =>
        AppException.Validation("evidenceMediaIds",
            "Upload completion evidence before submitting work for verification.");
}

/// <summary>
/// Shared guards for every admin write. The row version is folded into the UPDATE's
/// WHERE clause, so two concurrent edits cannot both succeed against the same version.
/// </summary>
internal static class WorkflowGuard
{
    public static async Task<Report> LoadForMutationAsync(
        IUniFixDbContext db,
        ICurrentUser current,
        Guid reportId,
        string? rowVersion,
        CancellationToken ct)
    {
        var report = await db.Reports.AsNoTracking().FirstOrDefaultAsync(r => r.Id == reportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Report not found.");

        if (!ReportRules.CanView(current, report))
            throw AppException.NotFound("report_not_found", "Report not found.");

        var expected = ReportRules.RequireRowVersion(rowVersion);
        if (!ReportRules.MatchesRowVersion(report.UpdatedAt, expected))
            throw AppException.Conflict("stale_row",
                "This report changed since you opened it. Refresh and try again.");
        return report;
    }

    public static void EnsureUpdated(int rows)
    {
        if (rows == 0)
            throw AppException.Conflict("stale_row",
                "This report changed since you opened it. Refresh and try again.");
    }

    public static async Task EndActiveAssignmentAsync(
        IUniFixDbContext db, Guid reportId, string reason, DateTime now, CancellationToken ct) =>
        await db.Assignments
            .Where(a => a.ReportId == reportId && a.IsActive)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(a => a.IsActive, false)
                .SetProperty(a => a.EndedAt, now)
                .SetProperty(a => a.EndReason, reason), ct);
}

public sealed class AssignReportHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public AssignReportHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public async Task<ReportDetailDto> HandleAsync(
        Guid reportId,
        AssignReportRequest request,
        CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var report = await WorkflowGuard.LoadForMutationAsync(
            _db, _current, reportId, request.RowVersion, ct);

        if (ReportRules.IsTerminal(report.Status))
            throw AppException.Conflict("report_closed", "A closed report cannot be assigned.");

        // Assignment is the only way onto Assigned. InProgress admin reassignments
        // must first move the report back to UnderReview so the old assignment ends.
        var target = report.Status switch
        {
            ReportStatus.UnderReview or ReportStatus.OnHold or ReportStatus.Reopened
                or ReportStatus.Assigned => ReportStatus.Assigned,
            ReportStatus.InProgress => throw AppException.Conflict("invalid_transition",
                "Move an in-progress report to UnderReview before assigning it."),
            ReportStatus.Submitted => throw AppException.Conflict("invalid_transition",
                "Start reviewing this report before assigning a department and technician."),
            _ => throw AppException.Conflict("invalid_transition",
                $"A {report.Status} report cannot be assigned.")
        };

        var technician = await _db.Users
            .Include(u => u.Roles).ThenInclude(r => r.Role)
            .FirstOrDefaultAsync(u => u.Id == request.TechnicianId && u.IsActive && u.DeletedAt == null, ct)
            ?? throw AppException.NotFound("technician_not_found", "Technician not found.");

        if (!technician.Roles.Any(r => r.Role.Name == RoleName.Technician))
            throw AppException.Validation("technicianId", "The selected user is not a technician.");
        if (technician.UniversityId != report.UniversityId)
            throw AppException.Validation("technicianId", "The technician belongs to a different university.");

        Guid departmentId;
        if (request.DepartmentId is { } suppliedId)
        {
            var department = await _db.Departments
                .FirstOrDefaultAsync(d => d.Id == suppliedId && d.UniversityId == report.UniversityId
                    && d.IsActive, ct)
                ?? throw AppException.NotFound("department_not_found",
                    "Department not found in this university.");
            departmentId = department.Id;
        }
        else
        {
            departmentId = await _db.CategoryDepartments
                .Where(cd => cd.CategoryId == report.CategoryId && cd.IsDefault)
                .Select(cd => cd.DepartmentId)
                .FirstOrDefaultAsync(ct);
            if (departmentId == Guid.Empty)
                throw AppException.Validation("departmentId", "Choose a department for this assignment.");
        }

        if (technician.DepartmentId != departmentId)
            throw AppException.Validation("departmentId",
                $"{technician.FullName} is not assigned to this department. "
                + "Choose a technician from the selected department or update their account.");

        PriorityLevel? newPriority = null;
        DateTime? newDueAt = null;
        if (!string.IsNullOrWhiteSpace(request.Priority))
        {
            if (!Enum.TryParse<PriorityLevel>(request.Priority, ignoreCase: true, out var parsed))
                throw AppException.Validation("priority", $"Unknown priority '{request.Priority}'.");
            if (string.IsNullOrWhiteSpace(request.Note))
                throw AppException.Validation("note", "A reason is required when changing priority.");
            newPriority = parsed;
            var capHours = await ReportRules.PriorityCapHoursAsync(_db, report.UniversityId, parsed, ct);
            newDueAt = report.SubmittedAt.AddHours(Math.Min(
                await _db.Categories.Where(c => c.Id == report.CategoryId)
                    .Select(c => c.SlaHours).FirstAsync(ct),
                capHours));
        }

        var expected = ReportRules.RequireRowVersion(request.RowVersion);
        var now = DateTime.UtcNow;

        var updated = await _db.Reports
            .Where(r => r.Id == reportId && r.UpdatedAt == expected)
            .ExecuteUpdateAsync(setters =>
            {
                setters
                    .SetProperty(r => r.Status, target)
                    .SetProperty(r => r.UpdatedAt, now)
                    .SetProperty(r => r.FirstResponseAt, report.FirstResponseAt ?? now)
                    .SetProperty(r => r.CurrentAssigneeId, technician.Id)
                    .SetProperty(r => r.AssignedDepartmentId, departmentId);
                if (newPriority is { } priority)
                {
                    setters
                        .SetProperty(r => r.Priority, priority)
                        .SetProperty(r => r.DueAt, newDueAt);
                }
            }, ct);
        WorkflowGuard.EnsureUpdated(updated);

        await WorkflowGuard.EndActiveAssignmentAsync(_db, reportId, "Reassigned", now, ct);

        _db.Assignments.Add(new Assignment
        {
            Id = Guid.NewGuid(),
            UniversityId = report.UniversityId,
            ReportId = report.Id,
            DepartmentId = departmentId,
            TechnicianId = technician.Id,
            AssignedById = _current.UserId,
            Note = request.Note,
            AssignedAt = now,
            IsActive = true
        });

        NotificationFanout.Add(
            _db,
            report,
            new NotificationRules.Planned(
                technician.Id,
                NotificationType.ReportAssigned,
                "New assigned task",
                $"{report.ReferenceNumber}: {report.Title}"),
            now);
        if (report.ReporterId != _current.UserId)
        {
            NotificationFanout.Add(
                _db,
                report,
                new NotificationRules.Planned(
                    report.ReporterId,
                    NotificationType.StatusChanged,
                    "A technician was assigned to your report",
                    $"{report.ReferenceNumber}: {report.Title}"),
                now);
        }

        var note = $"Assigned to {technician.FullName}";
        if (newPriority is { } changedPriority)
            note += $"; priority {report.Priority} → {changedPriority}: {request.Note}";

        _db.ReportHistory.Add(new ReportHistory
        {
            ReportId = report.Id,
            UniversityId = report.UniversityId,
            ChangedById = _current.UserId,
            OldStatus = report.Status,
            NewStatus = target,
            Note = note,
            CreatedAt = now
        });

        await _db.SaveChangesAsync(ct);
        return await ReportDetailLoader.LoadAsync(_db, _current, _signer, report.Id, ct);
    }
}

public sealed class ChangeReportStatusHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public ChangeReportStatusHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public async Task<ReportDetailDto> HandleAsync(
        Guid reportId,
        ChangeStatusRequest request,
        CancellationToken ct)
    {
        var requestedStatus = request.To ?? request.Status;
        if (!Enum.TryParse<ReportStatus>(requestedStatus, ignoreCase: true, out var target))
            throw AppException.Validation("to", $"Unknown status '{requestedStatus}'.");

        var report = await WorkflowGuard.LoadForMutationAsync(
            _db, _current, reportId, request.RowVersion, ct);

        if (!StatusMachine.IsAllowed(report.Status, target))
            throw AppException.Conflict("invalid_transition",
                $"A report cannot move from {report.Status} to {target}.");

        if (target == ReportStatus.Assigned)
            throw AppException.Conflict("invalid_transition",
                "Use the assignment endpoint to choose a department and technician.");

        EnsureActorMayMove(_current, report, target);

        var reasonRequired = target is ReportStatus.Rejected or ReportStatus.OnHold or ReportStatus.Reopened
            || (report.Status == ReportStatus.OnHold && target == ReportStatus.InProgress)
            || (report.Status == ReportStatus.PendingVerification && target == ReportStatus.InProgress);
        if (reasonRequired && string.IsNullOrWhiteSpace(request.Note))
            throw AppException.Validation("note", "A reason is required for this change.");

        IReadOnlyList<Guid>? validEvidence = null;
        if (target == ReportStatus.PendingVerification)
        {
            var completionMedia = await _db.ReportMedia
                .AsNoTracking()
                .Where(m => m.ReportId == reportId && m.Kind == MediaKind.Completion)
                .ToListAsync(ct);
            validEvidence = EvidenceRules.Validate(
                request.EvidenceMediaIds, completionMedia, _current.UserId);
        }

        var expected = ReportRules.RequireRowVersion(request.RowVersion);
        var now = DateTime.UtcNow;
        string? noReason = null;
        DateTime? noDate = null;
        Guid? noId = null;

        var updated = await _db.Reports
            .Where(r => r.Id == reportId && r.UpdatedAt == expected)
            .ExecuteUpdateAsync(setters =>
            {
                setters
                    .SetProperty(r => r.Status, target)
                    .SetProperty(r => r.UpdatedAt, now)
                    .SetProperty(r => r.FirstResponseAt, report.FirstResponseAt ?? now);

                switch (target)
                {
                    case ReportStatus.UnderReview:
                        setters
                            .SetProperty(r => r.CurrentAssigneeId, noId)
                            .SetProperty(r => r.AssignedDepartmentId, noId);
                        break;
                    case ReportStatus.Resolved:
                        setters
                            .SetProperty(r => r.ResolvedAt, now)
                            .SetProperty(r => r.ClosedAt, now)
                            .SetProperty(r => r.HoldReason, noReason);
                        break;
                    case ReportStatus.Rejected:
                        setters
                            .SetProperty(r => r.RejectionReason, request.Note)
                            .SetProperty(r => r.ClosedAt, now);
                        break;
                    case ReportStatus.Withdrawn:
                        setters.SetProperty(r => r.ClosedAt, now);
                        break;
                    case ReportStatus.OnHold:
                        setters.SetProperty(r => r.HoldReason, request.Note);
                        break;
                    case ReportStatus.Reopened:
                        setters
                            .SetProperty(r => r.ReopenedCount, report.ReopenedCount + 1)
                            .SetProperty(r => r.ResolvedAt, noDate)
                            .SetProperty(r => r.ClosedAt, noDate)
                            .SetProperty(r => r.RejectionReason, noReason)
                            .SetProperty(r => r.HoldReason, noReason);
                        break;
                    case ReportStatus.InProgress:
                        setters.SetProperty(r => r.HoldReason, noReason);
                        break;
                }
            }, ct);
        WorkflowGuard.EnsureUpdated(updated);

        if (target is ReportStatus.UnderReview or ReportStatus.Rejected)
        {
            var reason = target == ReportStatus.Rejected ? "Rejected" : "Unassigned";
            await WorkflowGuard.EndActiveAssignmentAsync(_db, reportId, reason, now, ct);
        }

        if (target == ReportStatus.InProgress)
        {
            await _db.Assignments
                .Where(a => a.ReportId == reportId && a.IsActive && a.AcceptedAt == null)
                .ExecuteUpdateAsync(setters => setters.SetProperty(a => a.AcceptedAt, now), ct);
        }

        _db.ReportHistory.Add(new ReportHistory
        {
            ReportId = report.Id,
            UniversityId = report.UniversityId,
            ChangedById = _current.UserId,
            OldStatus = report.Status,
            NewStatus = target,
            Note = request.Note,
            CreatedAt = now
        });

        await AddWorkLogEntryAsync(report, report.Status, target, request.Note, now, ct);
        await AddTransitionNotificationsAsync(report, report.Status, target, now, ct);
        await _db.SaveChangesAsync(ct);
        return await ReportDetailLoader.LoadAsync(_db, _current, _signer, report.Id, ct);
    }

    /// <summary>
    /// In-app inbox rows for the affected party: reporter on resolve/reject/reopen,
    /// the assigned technician when verification sends work back. Admins are only
    /// loaded for a student-initiated reopen, which is the sole fan-out case.
    /// </summary>
    private async Task AddTransitionNotificationsAsync(
        Report report,
        ReportStatus from,
        ReportStatus to,
        DateTime now,
        CancellationToken ct)
    {
        IReadOnlyCollection<Guid> adminIds = Array.Empty<Guid>();
        if (NotificationRules.NeedsAdmins(from, to, report, _current.UserId))
            adminIds = await NotificationFanout.AdminIdsAsync(_db, report.UniversityId, ct);

        foreach (var planned in NotificationRules.ForTransition(
            report, from, to, _current.UserId, adminIds))
        {
            NotificationFanout.Add(_db, report, planned, now);
        }

        // Duplicate/follower reporters should receive progress updates for the primary report.
        var followers = await _db.Reports
            .AsNoTracking()
            .Where(r => r.DuplicateOfReportId == report.Id)
            .Select(r => new { r.Id, r.UniversityId, r.ReporterId, r.ReferenceNumber, r.Title })
            .ToListAsync(ct);

        foreach (var follower in followers)
        {
            if (follower.ReporterId == _current.UserId) continue;
            var (type, title) = NotificationRules.ReporterProgress(to);
            if (type is null || title is null) continue;

            var followerReport = new Report
            {
                Id = follower.Id,
                UniversityId = follower.UniversityId,
                ReporterId = follower.ReporterId,
                ReferenceNumber = follower.ReferenceNumber,
                Title = follower.Title
            };
            NotificationFanout.Add(_db, followerReport,
                new NotificationRules.Planned(
                    follower.ReporterId,
                    type.Value,
                    title,
                    $"{report.ReferenceNumber}: {report.Title} (primary report update)"),
                now);
        }
    }

    /// <summary>
    /// Hold and resume reasons belong in the technician work log as well as in the
    /// public status timeline. Other transitions are already visible in that timeline.
    /// </summary>
    private async Task AddWorkLogEntryAsync(
        Report report,
        ReportStatus from,
        ReportStatus to,
        string? note,
        DateTime now,
        CancellationToken ct)
    {
        WorkUpdateType? type = to == ReportStatus.OnHold
            ? WorkUpdateType.Hold
            : from == ReportStatus.OnHold && to == ReportStatus.InProgress
                ? WorkUpdateType.Resume
                : null;
        if (type is null) return;

        var assignment = await _db.Assignments
            .AsNoTracking()
            .Where(a => a.ReportId == report.Id && a.IsActive)
            .OrderByDescending(a => a.AssignedAt)
            .FirstOrDefaultAsync(ct);
        if (assignment is null) return;

        _db.WorkUpdates.Add(new WorkUpdate
        {
            Id = Guid.NewGuid(),
            UniversityId = report.UniversityId,
            ReportId = report.Id,
            AssignmentId = assignment.Id,
            AuthorId = _current.UserId,
            Type = type.Value,
            Description = string.IsNullOrWhiteSpace(note) ? type.Value.ToString() : note.Trim(),
            StatusFrom = from,
            StatusTo = to,
            IsInternal = true,
            CreatedAt = now
        });
    }

    private static void EnsureActorMayMove(ICurrentUser user, Report report, ReportStatus target)
    {
        var isAdmin = user.IsInRole(RoleName.Admin);
        var isTechnician = user.IsInRole(RoleName.Technician);
        var isReporter = report.ReporterId == user.UserId;

        if (target == ReportStatus.Withdrawn && !isReporter)
            throw AppException.Forbidden("Only the reporter may withdraw a report.");

        // Separation of duties: only an admin verifies and closes a job.
        if (target == ReportStatus.Resolved && !isAdmin)
            throw AppException.Forbidden("Only a supervisor can verify and resolve a report.");

        if (target == ReportStatus.PendingVerification && !isTechnician)
            throw AppException.Forbidden("Only the assigned technician can submit work for verification.");

        if (report.Status == ReportStatus.Assigned && target == ReportStatus.InProgress && !isTechnician)
            throw AppException.Forbidden("Only the assigned technician may start a task.");

        if (report.Status == ReportStatus.PendingVerification &&
            target is (ReportStatus.InProgress or ReportStatus.OnHold) && !isAdmin)
            throw AppException.Forbidden("Only a supervisor can review completed work.");

        if (report.Status == ReportStatus.Rejected && target == ReportStatus.Reopened && !isAdmin)
            throw AppException.Forbidden("Only a supervisor can reopen a rejected report.");

        if (target == ReportStatus.Reopened && isReporter && !isAdmin && report.Status != ReportStatus.Resolved)
            throw AppException.Forbidden();

        if (target == ReportStatus.Reopened && isReporter && !isAdmin)
        {
            var closedAt = report.ClosedAt ?? report.ResolvedAt;
            if (closedAt is null || DateTime.UtcNow - closedAt.Value > TimeSpan.FromDays(14))
                throw AppException.Forbidden("A report can only be reopened within 14 days.");
        }

        if (isAdmin) return;

        if (isReporter && target is (ReportStatus.Withdrawn or ReportStatus.Reopened))
            return;

        if (isTechnician)
        {
            if (report.CurrentAssigneeId != user.UserId)
                throw AppException.Forbidden("This task is not assigned to you.");
            if (target is not (ReportStatus.InProgress or ReportStatus.OnHold
                or ReportStatus.PendingVerification))
                throw AppException.Forbidden("Technicians may only start, hold or submit work for verification.");
            return;
        }

        throw AppException.Forbidden();
    }
}

/// <summary>
/// Admin priority override. The SLA deadline is recomputed from submission time and
/// the reason is recorded in the append-only history note (no schema change needed).
/// </summary>
public sealed class SetReportPriorityHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public SetReportPriorityHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public async Task<ReportDetailDto> HandleAsync(
        Guid reportId, SetPriorityRequest request, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        if (!Enum.TryParse<PriorityLevel>(request.Priority, ignoreCase: true, out var priority))
            throw AppException.Validation("priority", $"Unknown priority '{request.Priority}'.");
        if (string.IsNullOrWhiteSpace(request.Reason))
            throw AppException.Validation("reason", "A reason is required for a priority override.");

        var report = await WorkflowGuard.LoadForMutationAsync(
            _db, _current, reportId, request.RowVersion, ct);

        if (ReportRules.IsTerminal(report.Status))
            throw AppException.Conflict("report_closed", "A closed report cannot be reprioritised.");
        if (report.Priority == priority)
            throw AppException.Conflict("priority_unchanged", "The report already has this priority.");

        var slaHours = await _db.Categories.Where(c => c.Id == report.CategoryId)
            .Select(c => c.SlaHours).FirstAsync(ct);
        var capHours = await ReportRules.PriorityCapHoursAsync(_db, report.UniversityId, priority, ct);
        var dueAt = report.SubmittedAt.AddHours(Math.Min(slaHours, capHours));

        var expected = ReportRules.RequireRowVersion(request.RowVersion);
        var now = DateTime.UtcNow;

        var updated = await _db.Reports
            .Where(r => r.Id == reportId && r.UpdatedAt == expected)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(r => r.Priority, priority)
                .SetProperty(r => r.DueAt, dueAt)
                .SetProperty(r => r.UpdatedAt, now), ct);
        WorkflowGuard.EnsureUpdated(updated);

        _db.ReportHistory.Add(new ReportHistory
        {
            ReportId = report.Id,
            UniversityId = report.UniversityId,
            ChangedById = _current.UserId,
            OldStatus = report.Status,
            NewStatus = report.Status,
            Note = $"Priority {report.Priority} → {priority}: {request.Reason.Trim()}",
            CreatedAt = now
        });

        await _db.SaveChangesAsync(ct);
        return await ReportDetailLoader.LoadAsync(_db, _current, _signer, report.Id, ct);
    }
}

/// <summary>
/// The small rule set shared by the verification queue and both decision actions.
/// Kept explicit so the admin-only boundary and reason rule can be unit tested.
/// </summary>
public static class VerificationRules
{
    public const string QueueStatus = nameof(ReportStatus.PendingVerification);

    public static bool CanDecide(ICurrentUser user) => user.IsInRole(RoleName.Admin);

    public static string? Reason(string? note) =>
        string.IsNullOrWhiteSpace(note) ? null : note.Trim();

    /// <summary>Only returning work to the technician needs a written reason.</summary>
    public static bool RequiresReason(ReportStatus target) => target == ReportStatus.InProgress;

    public static bool IsAwaitingVerification(ReportStatus status) =>
        status == ReportStatus.PendingVerification;
}

/// <summary>
/// Admin verification decisions. Only reports awaiting verification can be decided
/// here. Both actions delegate to the authoritative status handler, so reasons,
/// rowVersion guards, history entries and tenant rules stay single-sourced.
/// </summary>
public sealed class VerificationDecisionHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly ChangeReportStatusHandler _status;

    public VerificationDecisionHandler(
        IUniFixDbContext db,
        ICurrentUser current,
        ChangeReportStatusHandler status)
    {
        _db = db;
        _current = current;
        _status = status;
    }

    public Task<ReportDetailDto> ResolveAsync(
        Guid reportId, VerificationDecisionRequest request, CancellationToken ct) =>
        DecideAsync(reportId, request, ReportStatus.Resolved, ct);

    public Task<ReportDetailDto> ReturnToWorkAsync(
        Guid reportId, VerificationDecisionRequest request, CancellationToken ct) =>
        DecideAsync(reportId, request, ReportStatus.InProgress, ct);

    private async Task<ReportDetailDto> DecideAsync(
        Guid reportId,
        VerificationDecisionRequest request,
        ReportStatus target,
        CancellationToken ct)
    {
        if (!VerificationRules.CanDecide(_current))
            throw AppException.Forbidden("Only supervisors can verify completed work.");

        var note = VerificationRules.Reason(request.Note);
        if (VerificationRules.RequiresReason(target) && note is null)
            throw AppException.Validation("note", "A reason is required when returning work to InProgress.");

        var report = await _db.Reports.AsNoTracking()
            .FirstOrDefaultAsync(r => r.Id == reportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Report not found.");

        if (!ReportRules.CanView(_current, report))
            throw AppException.NotFound("report_not_found", "Report not found.");

        // Check the token before the status guard. If the report changed after the admin
        // opened it, the caller must refresh; reporting invalid_transition here would
        // hide a concurrent edit. The status handler repeats this check inside the
        // guarded UPDATE, so the alias stays single-sourced and race-safe.
        var expected = ReportRules.RequireRowVersion(request.RowVersion);
        if (!ReportRules.MatchesRowVersion(report.UpdatedAt, expected))
            throw AppException.Conflict("stale_row",
                "This report changed since you opened it. Refresh and try again.");

        // An alias must never be a back door into another workflow edge (for example
        // starting an Assigned report or resolving work that was never submitted).
        if (!VerificationRules.IsAwaitingVerification(report.Status))
            throw AppException.Conflict("invalid_transition",
                "Only reports awaiting verification can be verified.");

        return await _status.HandleAsync(reportId,
            new ChangeStatusRequest(target.ToString(), note, request.RowVersion), ct);
    }
}

public sealed class WithdrawReportHandler
{
    private readonly ChangeReportStatusHandler _status;

    public WithdrawReportHandler(ChangeReportStatusHandler status) => _status = status;

    public Task<ReportDetailDto> HandleAsync(
        Guid reportId, WithdrawReportRequest request, CancellationToken ct) =>
        _status.HandleAsync(reportId,
            new ChangeStatusRequest("Withdrawn", null, request.RowVersion), ct);
}
