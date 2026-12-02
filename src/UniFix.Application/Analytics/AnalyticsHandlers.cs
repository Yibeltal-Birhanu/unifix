using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Application.Reports;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Analytics;

public sealed record StatusCountDto(string Status, int Count);

public sealed record TrendPointDto(DateOnly Date, int Submitted, int Resolved);

public sealed record SatisfactionDto(double Average, int Count);

public sealed record OverviewDto(
    int SubmittedToday,
    int Open,
    int Overdue,
    int ResolvedThisWeek,
    double AverageResolutionHours,
    IReadOnlyList<StatusCountDto> ByStatus,
    IReadOnlyList<TrendPointDto> Last7Days,
    SatisfactionDto Satisfaction);

public sealed class GetOverviewHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IClock _clock;

    public GetOverviewHandler(IUniFixDbContext db, ICurrentUser current, IClock clock)
    {
        _db = db;
        _current = current;
        _clock = clock;
    }

    public async Task<OverviewDto> HandleAsync(CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var now = _clock.UtcNow;
        var todayStart = new DateTime(now.Year, now.Month, now.Day, 0, 0, 0, DateTimeKind.Utc);
        var weekAgo = now.AddDays(-7);
        var windowStart = todayStart.AddDays(-6);

        var openStatuses = new[]
        {
            ReportStatus.Submitted, ReportStatus.UnderReview, ReportStatus.Assigned,
            ReportStatus.InProgress, ReportStatus.OnHold, ReportStatus.PendingVerification,
            ReportStatus.Reopened
        };

        // Materialize a small projection and aggregate in memory. PostgreSQL enum
        // columns cannot be compared with string parameters, so server-side
        // status predicates are avoided here (MVP data volumes are small).
        var rows = await _db.Reports.AsNoTracking()
            .Select(r => new { r.Status, r.SubmittedAt, r.DueAt, r.ResolvedAt })
            .ToListAsync(ct);

        var submittedToday = rows.Count(r => r.SubmittedAt >= todayStart);
        var open = rows.Count(r => openStatuses.Contains(r.Status));
        var overdue = rows.Count(r => r.DueAt != null && r.DueAt < now && openStatuses.Contains(r.Status));
        var resolvedThisWeek = rows.Count(r => r.ResolvedAt != null && r.ResolvedAt >= weekAgo);

        var resolved = rows.Where(r => r.ResolvedAt != null).ToList();

        var averageHours = resolved.Count == 0
            ? 0
            : Math.Round(resolved.Average(r => (r.ResolvedAt!.Value - r.SubmittedAt).TotalHours), 1);

        var byStatus = rows.GroupBy(r => r.Status)
            .Select(g => new { Status = g.Key, Count = g.Count() })
            .ToList();

        var byStatusDto = Enum.GetValues<ReportStatus>()
            .Select(s => new StatusCountDto(
                s.ToString(),
                byStatus.FirstOrDefault(x => x.Status == s)?.Count ?? 0))
            .ToList();

        var submittedTimes = rows
            .Where(r => r.SubmittedAt >= windowStart)
            .Select(r => r.SubmittedAt)
            .ToList();

        var resolvedTimes = rows
            .Where(r => r.ResolvedAt != null && r.ResolvedAt >= windowStart)
            .Select(r => r.ResolvedAt!.Value)
            .ToList();

        var trend = Enumerable.Range(0, 7)
            .Select(offset => windowStart.AddDays(offset))
            .Select(day => new TrendPointDto(
                DateOnly.FromDateTime(day),
                submittedTimes.Count(t => t.Date == day.Date),
                resolvedTimes.Count(t => t.Date == day.Date)))
            .ToList();

        var ratings = await _db.Feedbacks.AsNoTracking()
            .Select(f => f.Rating)
            .ToListAsync(ct);

        var satisfaction = new SatisfactionDto(
            ratings.Count == 0 ? 0 : Math.Round(ratings.Average(), 1),
            ratings.Count);

        return new OverviewDto(
            submittedToday, open, overdue, resolvedThisWeek, averageHours, byStatusDto, trend, satisfaction);
    }
}
