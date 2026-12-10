using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Application.Notifications;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Reports;

public sealed class MarkDuplicateReportHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public MarkDuplicateReportHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public async Task<ReportDetailDto> HandleAsync(
        Guid reportId,
        MarkDuplicateRequest request,
        CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden("Only supervisors can mark reports as duplicates.");
        if (request.MasterReportId == Guid.Empty)
            throw AppException.Validation("masterReportId", "A master report is required.");
        if (request.MasterReportId == reportId)
            throw AppException.Validation("masterReportId", "A report cannot be marked as a duplicate of itself.");

        var report = await WorkflowGuard.LoadForMutationAsync(_db, _current, reportId, request.RowVersion, ct);
        var master = await _db.Reports
            .FirstOrDefaultAsync(r => r.Id == request.MasterReportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Master report not found.");

        if (!ReportRules.CanView(_current, master))
            throw AppException.NotFound("report_not_found", "Master report not found.");
        if (master.UniversityId != report.UniversityId)
            throw AppException.NotFound("report_not_found", "Master report not found.");
        if (master.DuplicateOfReportId is not null)
            throw AppException.Conflict("invalid_duplicate_target", "Choose the primary report, not another duplicate.");
        if (master.Status == ReportStatus.Withdrawn)
            throw AppException.Conflict("invalid_duplicate_target", "A withdrawn report cannot be the primary report.");
        var hasLinkedDuplicates = await _db.Reports.AsNoTracking().AnyAsync(r => r.DuplicateOfReportId == reportId, ct);
        if (hasLinkedDuplicates)
            throw AppException.Conflict("duplicate_has_children", "Unlink linked duplicate reports before marking this report as a duplicate.");
        if (report.DuplicateOfReportId == master.Id && report.Status == ReportStatus.Rejected)
            return await ReportDetailLoader.LoadAsync(_db, _current, _signer, reportId, ct);
        if (!StatusMachine.IsAllowed(report.Status, ReportStatus.Rejected))
            throw AppException.Conflict("invalid_transition",
                $"A report cannot move from {report.Status} to Rejected.");

        var note = string.IsNullOrWhiteSpace(request.Note)
            ? $"Duplicate of {master.ReferenceNumber}"
            : $"Duplicate of {master.ReferenceNumber}: {request.Note.Trim()}";
        var expected = ReportRules.RequireRowVersion(request.RowVersion);
        var now = DateTime.UtcNow;

        var updated = await _db.Reports
            .Where(r => r.Id == reportId && r.UpdatedAt == expected)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(r => r.Status, ReportStatus.Rejected)
                .SetProperty(r => r.UpdatedAt, now)
                .SetProperty(r => r.FirstResponseAt, report.FirstResponseAt ?? now)
                .SetProperty(r => r.RejectionReason, note)
                .SetProperty(r => r.ClosedAt, now)
                .SetProperty(r => r.DuplicateOfReportId, master.Id)
                .SetProperty(r => r.CurrentAssigneeId, (Guid?)null)
                .SetProperty(r => r.AssignedDepartmentId, (Guid?)null)
                .SetProperty(r => r.HoldReason, (string?)null), ct);
        WorkflowGuard.EnsureUpdated(updated);

        await WorkflowGuard.EndActiveAssignmentAsync(_db, reportId, "Marked duplicate", now, ct);

        _db.ReportHistory.Add(new ReportHistory
        {
            ReportId = report.Id,
            UniversityId = report.UniversityId,
            ChangedById = _current.UserId,
            OldStatus = report.Status,
            NewStatus = ReportStatus.Rejected,
            Note = note,
            CreatedAt = now
        });

        // Preserve audit trail in the duplicate, but keep work moving on the master.
        if (master.CurrentAssigneeId is { } technicianId && technicianId != _current.UserId)
        {
            NotificationFanout.Add(_db, master, new NotificationRules.Planned(
                technicianId,
                NotificationType.StatusChanged,
                "A duplicate report was linked",
                $"{master.ReferenceNumber}: duplicate {report.ReferenceNumber} linked by admin"),
                now);
        }

        if (report.ReporterId != _current.UserId)
        {
            NotificationFanout.Add(_db, report, new NotificationRules.Planned(
                report.ReporterId,
                NotificationType.StatusChanged,
                "Your report was linked to an existing report",
                $"{report.ReferenceNumber}: tracked under {master.ReferenceNumber}. You'll receive updates on the primary report."),
                now);
        }

        await _db.SaveChangesAsync(ct);
        return await ReportDetailLoader.LoadAsync(_db, _current, _signer, reportId, ct);
    }
}
