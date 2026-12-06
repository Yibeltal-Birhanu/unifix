using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Application.Notifications;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Reports;

/// <summary>
/// A student rates the completed job exactly once. Feedback is only available in the
/// Resolved state, so a reopened report keeps its original rating until it is resolved again.
/// </summary>
public sealed class SubmitFeedbackHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public SubmitFeedbackHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public async Task<ReportDetailDto> HandleAsync(
        Guid reportId,
        SubmitFeedbackRequest request,
        CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Student))
            throw AppException.Forbidden("Only the student who reported this issue can leave feedback.");

        var report = await _db.Reports.FirstOrDefaultAsync(r => r.Id == reportId, ct)
            ?? throw AppException.NotFound("report_not_found", "Report not found.");

        if (report.ReporterId != _current.UserId)
            throw AppException.NotFound("report_not_found", "Report not found.");

        if (report.Status != ReportStatus.Resolved)
            throw AppException.Validation("report", "Feedback can only be submitted after the report is resolved.");

        if (request.Rating is < 1 or > 5)
            throw AppException.Validation("rating", "Rating must be between 1 and 5.");

        var comment = request.Comment?.Trim();
        if (comment is { Length: > 1000 })
            throw AppException.Validation("comment", "Comment must be 1000 characters or fewer.");

        var existing = await _db.Feedbacks.AnyAsync(f => f.ReportId == reportId, ct);
        if (existing)
            throw AppException.Conflict("feedback_exists", "Feedback has already been submitted for this report.");

        var now = DateTime.UtcNow;
        _db.Feedbacks.Add(new Feedback
        {
            Id = Guid.NewGuid(),
            ReportId = reportId,
            StudentId = _current.UserId,
            Rating = request.Rating,
            Comment = string.IsNullOrWhiteSpace(comment) ? null : comment,
            CreatedAt = now
        });

        var adminIds = await NotificationFanout.AdminIdsAsync(_db, report.UniversityId, ct);
        foreach (var planned in NotificationRules.ForFeedback(report, request.Rating, _current.UserId, adminIds))
            NotificationFanout.Add(_db, report, planned, now);

        await _db.SaveChangesAsync(ct);
        return await ReportDetailLoader.LoadAsync(_db, _current, _signer, reportId, ct);
    }
}
