using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Reports;

/// <summary>
/// Guards shared by the technician work log. Notes and time entries are append-only;
/// they never invalidate a report's rowVersion because they do not change report state.
/// </summary>
public static class WorkUpdateRules
{
    public static string ValidateDescription(string? description)
    {
        var value = (description ?? string.Empty).Trim();
        if (value.Length is < 1 or > 2000)
            throw AppException.Validation("description",
                "Description must be between 1 and 2000 characters.");
        return value;
    }

    public static int ValidateMinutes(int minutes)
    {
        if (minutes is < 1 or > 1440)
            throw AppException.Validation("minutes", "Minutes must be between 1 and 1440.");
        return minutes;
    }

    public static void EnsureCanWrite(ICurrentUser user, Report report, Assignment assignment)
    {
        if (!user.IsInRole(RoleName.Technician) || user.UniversityId is null)
            throw AppException.Forbidden("Only technicians can add work updates.");

        if (!assignment.IsActive || assignment.TechnicianId != user.UserId ||
            report.CurrentAssigneeId != user.UserId)
        {
            throw AppException.Forbidden("This task is not assigned to you.");
        }

        if (report.Status is not (ReportStatus.InProgress or ReportStatus.OnHold))
        {
            throw AppException.Conflict("invalid_status",
                "Accept the task before adding work notes or time logs.");
        }
    }

    public static void EnsureCanRead(ICurrentUser user, Report report)
    {
        if (user.IsInRole(RoleName.Admin)) return;

        if (user.IsInRole(RoleName.Technician))
        {
            // Match report detail: another technician's task must look like it does not exist.
            if (report.CurrentAssigneeId != user.UserId)
                throw AppException.NotFound("report_not_found", "Report not found.");
            return;
        }

        throw AppException.Forbidden("Work notes are internal to technicians and supervisors.");
    }
}

public sealed class CreateWorkUpdateHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public CreateWorkUpdateHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<WorkUpdateDto> HandleAsync(
        Guid reportId, CreateWorkUpdateRequest request, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Technician) || _current.UniversityId is null)
            throw AppException.Forbidden("Only technicians can add work updates.");

        var description = WorkUpdateRules.ValidateDescription(request.Description);
        var report = await LoadReportAsync(reportId, ct);
        var assignment = await LoadAssignmentAsync(reportId, ct);
        WorkUpdateRules.EnsureCanWrite(_current, report, assignment);

        var author = await LoadAuthorAsync(ct);
        var update = new WorkUpdate
        {
            Id = Guid.NewGuid(),
            UniversityId = report.UniversityId,
            ReportId = report.Id,
            AssignmentId = assignment.Id,
            AuthorId = _current.UserId,
            Author = author,
            Type = WorkUpdateType.Note,
            Description = description,
            IsInternal = true,
            CreatedAt = DateTime.UtcNow
        };

        _db.WorkUpdates.Add(update);
        await _db.SaveChangesAsync(ct);
        return Map(update, author);
    }

    private async Task<Report> LoadReportAsync(Guid reportId, CancellationToken ct) =>
        await _db.Reports.FirstOrDefaultAsync(r => r.Id == reportId, ct)
        ?? throw AppException.NotFound("report_not_found", "Report not found.");

    private async Task<Assignment> LoadAssignmentAsync(Guid reportId, CancellationToken ct) =>
        await _db.Assignments.FirstOrDefaultAsync(
            a => a.ReportId == reportId && a.IsActive && a.TechnicianId == _current.UserId, ct)
        ?? throw AppException.NotFound("task_not_found", "This task is not assigned to you.");

    private async Task<User> LoadAuthorAsync(CancellationToken ct) =>
        await _db.Users.FirstOrDefaultAsync(u => u.Id == _current.UserId, ct)
        ?? throw AppException.Forbidden();

    private static WorkUpdateDto Map(WorkUpdate update, User author) => new(
        update.Id,
        update.Type.ToString(),
        update.Description,
        update.StatusFrom?.ToString(),
        update.StatusTo?.ToString(),
        update.MinutesSpent,
        update.IsInternal,
        update.CreatedAt,
        new UserRefDto(author.Id, author.FullName));
}

public sealed class LogWorkTimeHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public LogWorkTimeHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<WorkUpdateDto> HandleAsync(
        Guid reportId, LogWorkTimeRequest request, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Technician) || _current.UniversityId is null)
            throw AppException.Forbidden("Only technicians can add work updates.");

        var minutes = WorkUpdateRules.ValidateMinutes(request.Minutes);
        var description = string.IsNullOrWhiteSpace(request.Description)
            ? "Time logged"
            : WorkUpdateRules.ValidateDescription(request.Description);

        var report = await _db.Reports.FirstOrDefaultAsync(r => r.Id == reportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Report not found.");

        var assignment = await _db.Assignments.FirstOrDefaultAsync(
            a => a.ReportId == reportId && a.IsActive && a.TechnicianId == _current.UserId, ct)
            ?? throw AppException.NotFound("task_not_found", "This task is not assigned to you.");

        WorkUpdateRules.EnsureCanWrite(_current, report, assignment);

        var author = await _db.Users.FirstOrDefaultAsync(u => u.Id == _current.UserId, ct)
            ?? throw AppException.Forbidden();

        var update = new WorkUpdate
        {
            Id = Guid.NewGuid(),
            UniversityId = report.UniversityId,
            ReportId = report.Id,
            AssignmentId = assignment.Id,
            AuthorId = _current.UserId,
            Author = author,
            Type = WorkUpdateType.Note,
            Description = description,
            MinutesSpent = minutes,
            IsInternal = true,
            CreatedAt = DateTime.UtcNow
        };

        _db.WorkUpdates.Add(update);
        await _db.SaveChangesAsync(ct);

        return new WorkUpdateDto(
            update.Id,
            update.Type.ToString(),
            update.Description,
            null,
            null,
            update.MinutesSpent,
            update.IsInternal,
            update.CreatedAt,
            new UserRefDto(author.Id, author.FullName));
    }
}

public sealed class GetWorkUpdatesHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetWorkUpdatesHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<IReadOnlyList<WorkUpdateDto>> HandleAsync(Guid reportId, CancellationToken ct)
    {
        var report = await _db.Reports.FirstOrDefaultAsync(r => r.Id == reportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Report not found.");

        WorkUpdateRules.EnsureCanRead(_current, report);

        var updates = await _db.WorkUpdates
            .AsNoTracking()
            .Include(w => w.Author)
            .Where(w => w.ReportId == reportId)
            .OrderByDescending(w => w.CreatedAt).ThenByDescending(w => w.Id)
            .ToListAsync(ct);

        return updates.Select(w => new WorkUpdateDto(
            w.Id,
            w.Type.ToString(),
            w.Description,
            w.StatusFrom?.ToString(),
            w.StatusTo?.ToString(),
            w.MinutesSpent,
            w.IsInternal,
            w.CreatedAt,
            new UserRefDto(w.AuthorId, w.Author?.FullName ?? "Unknown"))).ToList();
    }
}
