using System.Text;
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

public sealed record RatingBucketDto(int Rating, int Count);

public sealed record BreakdownRowDto(
    Guid? Id,
    string Name,
    int Total,
    int Open,
    int Resolved,
    int Overdue,
    double AverageResolutionHours,
    double SlaCompliancePercent);

public sealed record DetailedAnalyticsDto(
    int Days,
    int TotalReports,
    int OpenReports,
    int ResolvedReports,
    int OverdueReports,
    int ResolvedWithinSlaCount,
    int ResolvedWithSlaCount,
    double SlaCompliancePercent,
    double AverageResolutionHours,
    double MedianResolutionHours,
    double AverageFirstResponseHours,
    SatisfactionDto Satisfaction,
    IReadOnlyList<RatingBucketDto> RatingDistribution,
    IReadOnlyList<StatusCountDto> ByStatus,
    IReadOnlyList<TrendPointDto> Trend,
    IReadOnlyList<BreakdownRowDto> ByCategory,
    IReadOnlyList<BreakdownRowDto> ByBuilding,
    IReadOnlyList<BreakdownRowDto> ByDepartment);

public sealed record AnalyticsFilter(
    int Days = 30,
    Guid? BuildingId = null,
    Guid? CategoryId = null,
    Guid? DepartmentId = null);

public sealed record OverviewDto(
    int SubmittedToday,
    int Open,
    int Overdue,
    int ResolvedThisWeek,
    double AverageResolutionHours,
    IReadOnlyList<StatusCountDto> ByStatus,
    IReadOnlyList<TrendPointDto> Last7Days,
    SatisfactionDto Satisfaction);

public static class AnalyticsCalculator
{
    private static readonly ReportStatus[] OpenStatusSet =
    [
        ReportStatus.Submitted, ReportStatus.UnderReview, ReportStatus.Assigned,
        ReportStatus.InProgress, ReportStatus.OnHold, ReportStatus.PendingVerification,
        ReportStatus.Reopened
    ];

    public static bool IsOpen(ReportStatus status) => OpenStatusSet.Contains(status);

    public static double Median(IReadOnlyList<double> values)
    {
        if (values.Count == 0) return 0;
        var sorted = values.OrderBy(x => x).ToArray();
        var mid = sorted.Length / 2;
        var raw = sorted.Length % 2 == 1
            ? sorted[mid]
            : (sorted[mid - 1] + sorted[mid]) / 2.0;
        return Math.Round(raw, 1);
    }

    public static string EscapeCsv(string? value)
    {
        if (string.IsNullOrEmpty(value)) return string.Empty;
        var normalized = value.Replace("\r\n", " ").Replace('\n', ' ').Replace('\r', ' ');
        // Neutralize spreadsheet formula injection while preserving visible text.
        if (normalized[0] is '=' or '+' or '-' or '@' or '\t')
            normalized = "'" + normalized;
        if (normalized.Contains(',') || normalized.Contains('"'))
            return $"\"{normalized.Replace("\"", "\"\"")}\"";
        return normalized;
    }
}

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

public sealed class GetDetailedAnalyticsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IClock _clock;

    public GetDetailedAnalyticsHandler(IUniFixDbContext db, ICurrentUser current, IClock clock)
    {
        _db = db;
        _current = current;
        _clock = clock;
    }

    public async Task<DetailedAnalyticsDto> HandleAsync(AnalyticsFilter filter, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var days = Math.Clamp(filter.Days <= 0 ? 30 : filter.Days, 7, 365);
        var now = _clock.UtcNow;
        var todayStart = new DateTime(now.Year, now.Month, now.Day, 0, 0, 0, DateTimeKind.Utc);
        var windowStart = todayStart.AddDays(-(days - 1));

        var query = _db.Reports.AsNoTracking().Where(r => r.SubmittedAt >= windowStart);

        if (filter.BuildingId is { } buildingId)
            query = query.Where(r => r.Location.BuildingId == buildingId);
        if (filter.CategoryId is { } categoryId)
            query = query.Where(r => r.CategoryId == categoryId);
        if (filter.DepartmentId is { } departmentId)
            query = query.Where(r => r.AssignedDepartmentId == departmentId);

        var rows = await query
            .Select(r => new ReportAnalyticsRow(
                r.Id,
                r.Status,
                r.SubmittedAt,
                r.FirstResponseAt,
                r.DueAt,
                r.ResolvedAt,
                r.Category.Id,
                r.Category.Name,
                r.Location.BuildingId,
                r.Location.Building.Name,
                r.AssignedDepartmentId,
                r.AssignedDepartment == null ? "Unassigned" : r.AssignedDepartment.Name,
                r.Feedback == null ? (int?)null : r.Feedback.Rating))
            .ToListAsync(ct);

        var total = rows.Count;
        var open = rows.Count(r => AnalyticsCalculator.IsOpen(r.Status));
        var resolvedRows = rows.Where(r => r.ResolvedAt != null).ToList();
        var overdue = rows.Count(r => r.DueAt != null && r.DueAt < now && AnalyticsCalculator.IsOpen(r.Status));

        var resolutionHours = resolvedRows
            .Select(r => Math.Max(0, (r.ResolvedAt!.Value - r.SubmittedAt).TotalHours))
            .ToList();
        var averageResolution = resolutionHours.Count == 0 ? 0 : Math.Round(resolutionHours.Average(), 1);
        var medianResolution = AnalyticsCalculator.Median(resolutionHours);

        var responseHours = rows
            .Where(r => r.FirstResponseAt != null)
            .Select(r => Math.Max(0, (r.FirstResponseAt!.Value - r.SubmittedAt).TotalHours))
            .ToList();
        var averageFirstResponse = responseHours.Count == 0 ? 0 : Math.Round(responseHours.Average(), 1);

        var resolvedWithSla = resolvedRows.Where(r => r.DueAt != null).ToList();
        var resolvedWithinSla = resolvedWithSla.Count(r => r.ResolvedAt!.Value <= r.DueAt!.Value);
        var slaCompliance = resolvedWithSla.Count == 0
            ? 100.0
            : Math.Round((double)resolvedWithinSla / resolvedWithSla.Count * 100.0, 1);

        var ratings = rows.Where(r => r.Rating != null).Select(r => r.Rating!.Value).ToList();
        var satisfaction = new SatisfactionDto(
            ratings.Count == 0 ? 0 : Math.Round(ratings.Average(), 1),
            ratings.Count);
        var ratingDist = Enumerable.Range(1, 5)
            .Reverse()
            .Select(star => new RatingBucketDto(star, ratings.Count(r => r == star)))
            .ToList();

        var byStatus = Enum.GetValues<ReportStatus>()
            .Select(status => new StatusCountDto(status.ToString(), rows.Count(r => r.Status == status)))
            .ToList();

        var trend = Enumerable.Range(0, days)
            .Select(offset => windowStart.AddDays(offset))
            .Select(day => new TrendPointDto(
                DateOnly.FromDateTime(day),
                rows.Count(r => r.SubmittedAt.Date == day.Date),
                resolvedRows.Count(r => r.ResolvedAt!.Value.Date == day.Date)))
            .ToList();

        List<BreakdownRowDto> BuildBreakdown<TKey>(
            Func<ReportAnalyticsRow, TKey> keySelector,
            Func<ReportAnalyticsRow, (Guid? Id, string Name)> metaSelector) where TKey : notnull =>
            rows.GroupBy(keySelector)
                .Select(group =>
                {
                    var meta = metaSelector(group.First());
                    var groupResolved = group.Where(r => r.ResolvedAt != null).ToList();
                    var groupSlaTotal = groupResolved.Count(r => r.DueAt != null);
                    var groupSlaOk = groupResolved.Count(r => r.DueAt != null && r.ResolvedAt!.Value <= r.DueAt!.Value);
                    var avgHours = groupResolved.Count == 0
                        ? 0
                        : Math.Round(groupResolved.Average(r => Math.Max(0, (r.ResolvedAt!.Value - r.SubmittedAt).TotalHours)), 1);
                    return new BreakdownRowDto(
                        meta.Id,
                        meta.Name,
                        group.Count(),
                        group.Count(r => AnalyticsCalculator.IsOpen(r.Status)),
                        groupResolved.Count,
                        group.Count(r => r.DueAt != null && r.DueAt < now && AnalyticsCalculator.IsOpen(r.Status)),
                        avgHours,
                        groupSlaTotal == 0 ? 100.0 : Math.Round((double)groupSlaOk / groupSlaTotal * 100.0, 1));
                })
                .OrderByDescending(b => b.Total)
                .ThenBy(b => b.Name)
                .ToList();

        var byCategory = BuildBreakdown(r => r.CategoryId, r => ((Guid?)r.CategoryId, r.CategoryName));
        var byBuilding = BuildBreakdown(r => r.BuildingId, r => ((Guid?)r.BuildingId, r.BuildingName));
        var byDepartment = BuildBreakdown(
            r => r.DepartmentId ?? Guid.Empty,
            r => (r.DepartmentId, r.DepartmentName));

        return new DetailedAnalyticsDto(
            days,
            total,
            open,
            resolvedRows.Count,
            overdue,
            resolvedWithinSla,
            resolvedWithSla.Count,
            slaCompliance,
            averageResolution,
            medianResolution,
            averageFirstResponse,
            satisfaction,
            ratingDist,
            byStatus,
            trend,
            byCategory,
            byBuilding,
            byDepartment);
    }

    private sealed record ReportAnalyticsRow(
        Guid Id,
        ReportStatus Status,
        DateTime SubmittedAt,
        DateTime? FirstResponseAt,
        DateTime? DueAt,
        DateTime? ResolvedAt,
        Guid CategoryId,
        string CategoryName,
        Guid BuildingId,
        string BuildingName,
        Guid? DepartmentId,
        string DepartmentName,
        int? Rating);
}

public sealed class ExportAnalyticsCsvHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IClock _clock;

    public ExportAnalyticsCsvHandler(IUniFixDbContext db, ICurrentUser current, IClock clock)
    {
        _db = db;
        _current = current;
        _clock = clock;
    }

    public async Task<(byte[] Bytes, string FileName)> HandleAsync(AnalyticsFilter filter, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden();

        var days = Math.Clamp(filter.Days <= 0 ? 30 : filter.Days, 7, 365);
        var now = _clock.UtcNow;
        var todayStart = new DateTime(now.Year, now.Month, now.Day, 0, 0, 0, DateTimeKind.Utc);
        var windowStart = todayStart.AddDays(-(days - 1));

        var query = _db.Reports.AsNoTracking().Where(r => r.SubmittedAt >= windowStart);

        if (filter.BuildingId is { } buildingId)
            query = query.Where(r => r.Location.BuildingId == buildingId);
        if (filter.CategoryId is { } categoryId)
            query = query.Where(r => r.CategoryId == categoryId);
        if (filter.DepartmentId is { } departmentId)
            query = query.Where(r => r.AssignedDepartmentId == departmentId);

        var rows = await query
            .OrderByDescending(r => r.SubmittedAt)
            .Select(r => new
            {
                r.ReferenceNumber,
                r.Title,
                r.Status,
                r.Priority,
                Building = r.Location.Building.Name,
                Location = r.Location.Name,
                Category = r.Category.Name,
                Department = r.AssignedDepartment == null ? "" : r.AssignedDepartment.Name,
                Assignee = r.CurrentAssignee == null ? "" : r.CurrentAssignee.FullName,
                r.SubmittedAt,
                r.FirstResponseAt,
                r.DueAt,
                r.ResolvedAt,
                Rating = r.Feedback == null ? (int?)null : r.Feedback.Rating,
                Comment = r.Feedback == null ? "" : r.Feedback.Comment ?? ""
            })
            .ToListAsync(ct);

        var sb = new StringBuilder();
        sb.AppendLine("Reference,Title,Status,Priority,Building,Location,Category,Department,Assignee,SubmittedAt,FirstResponseAt,DueAt,ResolvedAt,Overdue,StudentRating,StudentComment");

        foreach (var r in rows)
        {
            var isOverdue = r.DueAt != null && r.DueAt < now && AnalyticsCalculator.IsOpen(r.Status);
            sb.Append(AnalyticsCalculator.EscapeCsv(r.ReferenceNumber)).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Title)).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Status.ToString())).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Priority.ToString())).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Building)).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Location)).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Category)).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Department)).Append(',');
            sb.Append(AnalyticsCalculator.EscapeCsv(r.Assignee)).Append(',');
            sb.Append(r.SubmittedAt.ToString("O")).Append(',');
            sb.Append(r.FirstResponseAt?.ToString("O") ?? "").Append(',');
            sb.Append(r.DueAt?.ToString("O") ?? "").Append(',');
            sb.Append(r.ResolvedAt?.ToString("O") ?? "").Append(',');
            sb.Append(isOverdue ? "Yes" : "No").Append(',');
            sb.Append(r.Rating?.ToString() ?? "").Append(',');
            sb.AppendLine(AnalyticsCalculator.EscapeCsv(r.Comment));
        }

        var fileName = $"unifix-analytics-{now:yyyy-MM-dd}.csv";
        return (Encoding.UTF8.GetBytes(sb.ToString()), fileName);
    }
}
