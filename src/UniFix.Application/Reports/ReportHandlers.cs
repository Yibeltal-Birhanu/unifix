using System.Text;
using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Application.Notifications;
using UniFix.Contracts;
using UniFix.Domain;

namespace UniFix.Application.Reports;

public static class ReportRules
{
    /// <summary>The "open" set used by mobile filters and duplicate hints.</summary>
    public const string OpenStatuses =
        "Submitted,UnderReview,Assigned,InProgress,OnHold,PendingVerification,Reopened";

    public static bool IsTerminal(ReportStatus status) =>
        status is ReportStatus.Resolved or ReportStatus.Rejected or ReportStatus.Withdrawn;

    /// <summary>Priority caps the category SLA; it never extends it.</summary>
    public static int PriorityCapHours(PriorityLevel priority) => priority switch
    {
        PriorityLevel.Urgent => 4,
        PriorityLevel.High => 24,
        PriorityLevel.Normal => 72,
        PriorityLevel.Low => 168,
        _ => 72
    };

    public static int PriorityCapHours(PriorityLevel priority, University? university) =>
        university is null
            ? PriorityCapHours(priority)
            : priority switch
            {
                PriorityLevel.Urgent => university.UrgentSlaHours,
                PriorityLevel.High => university.HighSlaHours,
                PriorityLevel.Normal => university.NormalSlaHours,
                PriorityLevel.Low => university.LowSlaHours,
                _ => university.NormalSlaHours
            };

    public static async Task<int> PriorityCapHoursAsync(
        IUniFixDbContext db, Guid universityId, PriorityLevel priority, CancellationToken ct)
    {
        var university = await db.Universities.AsNoTracking()
            .Where(u => u.Id == universityId)
            .Select(u => new
            {
                u.UrgentSlaHours,
                u.HighSlaHours,
                u.NormalSlaHours,
                u.LowSlaHours
            })
            .FirstOrDefaultAsync(ct);

        if (university is null) return PriorityCapHours(priority);

        return priority switch
        {
            PriorityLevel.Urgent => university.UrgentSlaHours,
            PriorityLevel.High => university.HighSlaHours,
            PriorityLevel.Normal => university.NormalSlaHours,
            PriorityLevel.Low => university.LowSlaHours,
            _ => university.NormalSlaHours
        };
    }

    /// <summary>
    /// Stable optimistic-concurrency token. PostgreSQL timestamptz has microsecond
    /// precision while DateTime.Ticks has 100 ns steps, so truncate to microseconds
    /// to keep the value returned after a save identical to the next database read.
    /// </summary>
    public static string RowVersion(DateTime updatedAt) => (updatedAt.Ticks / 10 * 10).ToString();

    /// <summary>
    /// Parses the token sent by a client. A missing or malformed token is a client error:
    /// every admin mutation must be guarded, otherwise two supervisors can silently
    /// overwrite one another.
    /// </summary>
    public static DateTime RequireRowVersion(string? rowVersion)
    {
        if (string.IsNullOrWhiteSpace(rowVersion) ||
            !long.TryParse(rowVersion, out var ticks) ||
            ticks <= 0)
        {
            throw AppException.Validation("rowVersion", "Refresh the report and try again.");
        }

        return new DateTime(ticks, DateTimeKind.Utc);
    }

    /// <summary>True when a client's token still matches the row the client read.</summary>
    public static bool MatchesRowVersion(DateTime updatedAt, DateTime expected) =>
        updatedAt.Ticks / 10 * 10 == expected.Ticks;

    public static bool CanView(ICurrentUser user, Report report)
    {
        if (user.IsInRole(RoleName.Admin)) return true;
        if (user.IsInRole(RoleName.Technician)) return report.CurrentAssigneeId == user.UserId;
        if (user.IsInRole(RoleName.Student)) return report.ReporterId == user.UserId;
        return false;
    }
}

/// <summary>
/// A keyset cursor over (submitted_at desc, id desc). Encoding both columns avoids
/// skipping or repeating rows when several reports share a submission timestamp.
/// </summary>
public sealed record CursorKey(DateTime SubmittedAt, Guid Id);

/// <summary>
/// Technician task-list ordering key: overdue first, then earliest due date, then
/// higher priority, then a stable id tie-breaker. No due date sorts last.
/// </summary>
public readonly record struct TechnicianSortKey(
    int OverdueRank, DateTime DueAt, int PriorityRank, Guid Id);

public static class TechnicianTaskOrder
{
    public static TechnicianSortKey Key(
        DateTime? dueAt, ReportStatus status, PriorityLevel priority, Guid id, DateTime now) =>
        new(
            dueAt is { } value && value < now && !ReportRules.IsTerminal(status) ? 0 : 1,
            dueAt ?? DateTime.MaxValue,
            -(int)priority,
            id);

    public static int Compare(TechnicianSortKey left, TechnicianSortKey right)
    {
        var result = left.OverdueRank.CompareTo(right.OverdueRank);
        if (result != 0) return result;
        result = left.DueAt.CompareTo(right.DueAt);
        if (result != 0) return result;
        result = left.PriorityRank.CompareTo(right.PriorityRank);
        return result != 0 ? result : left.Id.CompareTo(right.Id);
    }

    public static string Encode(TechnicianSortKey key) =>
        Hashing.Base64Url(Encoding.UTF8.GetBytes(
            $"{key.OverdueRank}|{key.DueAt.Ticks}|{key.PriorityRank}|{key.Id:N}"));

    public static TechnicianSortKey? Decode(string? cursor)
    {
        if (string.IsNullOrWhiteSpace(cursor)) return null;
        try
        {
            var padded = cursor.Replace('-', '+').Replace('_', '/');
            padded = padded.PadRight(padded.Length + (4 - padded.Length % 4) % 4, '=');
            var parts = Encoding.UTF8.GetString(Convert.FromBase64String(padded)).Split('|');
            if (parts.Length != 4 ||
                !int.TryParse(parts[0], out var overdueRank) ||
                !long.TryParse(parts[1], out var ticks) ||
                !int.TryParse(parts[2], out var priorityRank) ||
                !Guid.TryParseExact(parts[3], "N", out var id))
            {
                return null;
            }

            return new TechnicianSortKey(overdueRank, new DateTime(ticks, DateTimeKind.Utc), priorityRank, id);
        }
        catch (Exception ex) when (ex is FormatException or ArgumentOutOfRangeException)
        {
            return null;
        }
    }
}

public static class Cursor
{
    public static string Encode(DateTime submittedAt, Guid id) =>
        Hashing.Base64Url(Encoding.UTF8.GetBytes(
            $"{submittedAt.ToUniversalTime().Ticks}|{id:N}"));

    public static CursorKey? Decode(string? cursor)
    {
        if (string.IsNullOrWhiteSpace(cursor)) return null;
        try
        {
            var padded = cursor.Replace('-', '+').Replace('_', '/');
            padded = padded.PadRight(padded.Length + (4 - padded.Length % 4) % 4, '=');
            var text = Encoding.UTF8.GetString(Convert.FromBase64String(padded));
            var parts = text.Split('|');
            if (parts.Length != 2 || !long.TryParse(parts[0], out var ticks))
                return null;

            // Accept legacy timestamp-only cursors from bookmarks made in week 3.
            var id = Guid.TryParseExact(parts[1], "N", out var parsed) ? parsed : Guid.Empty;
            return new CursorKey(new DateTime(ticks, DateTimeKind.Utc), id);
        }
        catch (FormatException)
        {
            return null;
        }
    }
}

public sealed record ReportListQuery(
    string? Status,
    Guid? BuildingId,
    Guid? CategoryId,
    Guid? LocationId,
    string? Search,
    bool OverdueOnly,
    string? Cursor,
    int Limit,
    string? Priority = null,
    Guid? AssigneeId = null,
    DateTime? From = null,
    DateTime? To = null);

public sealed class GetReportsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;

    public GetReportsHandler(IUniFixDbContext db, ICurrentUser current)
    {
        _db = db;
        _current = current;
    }

    public async Task<PagedResult<ReportListItemDto>> HandleAsync(ReportListQuery query, CancellationToken ct)
    {
        var limit = Math.Clamp(query.Limit <= 0 ? 25 : query.Limit, 1, 100);
        var now = DateTime.UtcNow;

        var reports = _db.Reports.AsNoTracking().AsQueryable();

        if (_current.IsInRole(RoleName.Admin))
        {
            // Tenant filter already applies.
        }
        else if (_current.IsInRole(RoleName.Technician))
        {
            reports = reports.Where(r => r.CurrentAssigneeId == _current.UserId);
        }
        else if (_current.IsInRole(RoleName.Student))
        {
            reports = reports.Where(r => r.ReporterId == _current.UserId);
        }
        else
        {
            throw AppException.Forbidden();
        }

        // A single status or a comma-separated set (used by the mobile "Open" filter).
        var statusFilters = new HashSet<ReportStatus>();
        if (!string.IsNullOrWhiteSpace(query.Status))
        {
            foreach (var part in query.Status.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            {
                if (!Enum.TryParse<ReportStatus>(part, ignoreCase: true, out var status))
                    throw AppException.Validation("status", $"Unknown status '{part}'.");
                statusFilters.Add(status);
            }
        }

        if (query.BuildingId is { } buildingId)
            reports = reports.Where(r => r.Location.BuildingId == buildingId);

        if (query.CategoryId is { } categoryId)
            reports = reports.Where(r => r.CategoryId == categoryId);

        if (query.LocationId is { } locationId)
            reports = reports.Where(r => r.LocationId == locationId);

        if (query.AssigneeId is { } assigneeId)
            reports = reports.Where(r => r.CurrentAssigneeId == assigneeId);

        if (query.From is { } from)
            reports = reports.Where(r => r.SubmittedAt >= from);

        if (query.To is { } to)
            reports = reports.Where(r => r.SubmittedAt <= to);

        if (!string.IsNullOrWhiteSpace(query.Search))
        {
            var term = $"%{query.Search.Trim().ToLowerInvariant()}%";
            reports = reports.Where(r =>
                EF.Functions.Like(r.Title.ToLower(), term) ||
                EF.Functions.Like(r.ReferenceNumber.ToLower(), term) ||
                EF.Functions.Like(r.Location.Name.ToLower(), term));
        }

        var priorityFilters = new HashSet<PriorityLevel>();
        if (!string.IsNullOrWhiteSpace(query.Priority))
        {
            foreach (var part in query.Priority.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            {
                if (!Enum.TryParse<PriorityLevel>(part, ignoreCase: true, out var priority))
                    throw AppException.Validation("priority", $"Unknown priority '{part}'.");
                priorityFilters.Add(priority);
            }
        }

        // Enum-backed predicates are applied on the small projected set because
        // PostgreSQL enum columns are read as strings through a value converter.
        var rows = await reports
            .Select(r => new
            {
                r.Id,
                r.ReferenceNumber,
                r.Title,
                r.Status,
                r.Priority,
                r.SubmittedAt,
                r.DueAt,
                r.UpdatedAt,
                LocationId = r.Location.Id,
                LocationName = r.Location.Name,
                BuildingName = r.Location.Building.Name,
                CategoryId = r.Category.Id,
                CategoryName = r.Category.Name,
                CategoryCode = r.Category.Code,
                CategoryPriority = r.Category.DefaultPriority,
                AssigneeId = r.CurrentAssignee == null ? (Guid?)null : r.CurrentAssignee.Id,
                AssigneeName = r.CurrentAssignee == null ? null : r.CurrentAssignee.FullName,
                DepartmentId = r.AssignedDepartment == null ? (Guid?)null : r.AssignedDepartment.Id,
                DepartmentName = r.AssignedDepartment == null ? null : r.AssignedDepartment.Name,
                HasFeedback = r.Feedback != null,
                FeedbackRating = r.Feedback == null ? (int?)null : r.Feedback.Rating
            })
            .ToListAsync(ct);

        var filtered = rows.AsEnumerable();
        if (statusFilters.Count > 0)
            filtered = filtered.Where(r => statusFilters.Contains(r.Status));
        if (priorityFilters.Count > 0)
            filtered = filtered.Where(r => priorityFilters.Contains(r.Priority));
        if (query.OverdueOnly)
            filtered = filtered.Where(r => r.DueAt != null && r.DueAt < now && !ReportRules.IsTerminal(r.Status));

        var total = filtered.Count();

        // Technicians work the most urgent deadline first. Admin and student queues keep
        // the documented newest-first ordering so this change cannot reshuffle those views.
        var technicianTasks = _current.IsInRole(RoleName.Technician);
        if (technicianTasks && TechnicianTaskOrder.Decode(query.Cursor) is { } taskCursor)
        {
            filtered = filtered.Where(r => TechnicianTaskOrder.Compare(
                TechnicianTaskOrder.Key(r.DueAt, r.Status, r.Priority, r.Id, now), taskCursor) > 0);
        }
        else if (!technicianTasks && Cursor.Decode(query.Cursor) is { } cursor)
        {
            filtered = filtered.Where(r =>
                r.SubmittedAt < cursor.SubmittedAt ||
                (r.SubmittedAt == cursor.SubmittedAt && r.Id.CompareTo(cursor.Id) < 0));
        }

        var matches = filtered.ToList();
        if (technicianTasks)
        {
            matches.Sort((left, right) => TechnicianTaskOrder.Compare(
                TechnicianTaskOrder.Key(left.DueAt, left.Status, left.Priority, left.Id, now),
                TechnicianTaskOrder.Key(right.DueAt, right.Status, right.Priority, right.Id, now)));
        }
        else
        {
            matches = matches
                .OrderByDescending(r => r.SubmittedAt)
                .ThenByDescending(r => r.Id)
                .ToList();
        }

        var pageRows = matches.Take(limit + 1).ToList();

        var page = pageRows.Take(limit).Select(r => new ReportListItemDto(
            r.Id,
            r.ReferenceNumber,
            r.Title,
            r.Status.ToString(),
            r.Priority.ToString(),
            r.SubmittedAt,
            r.DueAt,
            r.DueAt is not null && r.DueAt < now && !ReportRules.IsTerminal(r.Status),
            new LocationRefDto(r.LocationId, r.LocationName, r.BuildingName),
            new CategoryRefDto(r.CategoryId, r.CategoryName, r.CategoryCode, r.CategoryPriority.ToString()),
            r.AssigneeId is null ? null : new UserRefDto(r.AssigneeId.Value, r.AssigneeName!),
            r.DepartmentId is null ? null : new DepartmentRefDto(r.DepartmentId.Value, r.DepartmentName!),
            ReportRules.RowVersion(r.UpdatedAt),
            r.HasFeedback,
            r.FeedbackRating)).ToList();

        string? next = null;
        if (pageRows.Count > limit)
        {
            var last = pageRows[page.Count - 1];
            next = technicianTasks
                ? TechnicianTaskOrder.Encode(
                    TechnicianTaskOrder.Key(last.DueAt, last.Status, last.Priority, last.Id, now))
                : Cursor.Encode(last.SubmittedAt, last.Id);
        }

        return new PagedResult<ReportListItemDto>(page, next, total);
    }
}

/// <summary>
/// Admin-only verification queue. It is a forced, role-scoped view over the same
/// report query used by /reports, so tenant isolation, ordering and cursors stay
/// identical. No second query engine or verification table is introduced.
/// </summary>
public sealed class GetVerificationQueueHandler
{
    private readonly ICurrentUser _current;
    private readonly GetReportsHandler _reports;

    public GetVerificationQueueHandler(ICurrentUser current, GetReportsHandler reports)
    {
        _current = current;
        _reports = reports;
    }

    public Task<PagedResult<ReportListItemDto>> HandleAsync(
        Guid? buildingId,
        Guid? categoryId,
        Guid? locationId,
        string? priority,
        string? search,
        string? cursor,
        int limit,
        CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Admin))
            throw AppException.Forbidden("Only supervisors can view the verification queue.");

        return _reports.HandleAsync(
            new ReportListQuery(
                VerificationRules.QueueStatus,
                buildingId,
                categoryId,
                locationId,
                search,
                false,
                cursor,
                limit,
                priority),
            ct);
    }
}

/// <summary>
/// Technician-facing task list. It reuses the role-scoped /reports query so active
/// sorting and cursors stay identical, then adds the assignment-specific fields the
/// phone needs for accept/hold/resume actions.
/// </summary>
public sealed class GetMyAssignmentsHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly GetReportsHandler _reports;

    public GetMyAssignmentsHandler(IUniFixDbContext db, ICurrentUser current, GetReportsHandler reports)
    {
        _db = db;
        _current = current;
        _reports = reports;
    }

    public async Task<PagedResult<AssignmentListItemDto>> HandleAsync(
        string? status, string? cursor, int limit, CancellationToken ct)
    {
        if (!_current.IsInRole(RoleName.Technician) || _current.UniversityId is null)
            throw AppException.Forbidden("Only technicians can view their assignments.");

        var statusFilter = status?.Trim().ToLowerInvariant() switch
        {
            "active" => "Assigned,InProgress,OnHold,PendingVerification",
            "history" => "Resolved",
            null or "" => null,
            _ => status
        };

        var page = await _reports.HandleAsync(
            new ReportListQuery(statusFilter, null, null, null, null, false, cursor, limit), ct);

        var reportIds = page.Items.Select(r => r.Id).ToList();
        if (reportIds.Count == 0)
            return new PagedResult<AssignmentListItemDto>([], page.NextCursor, page.Total);

        var assignments = await _db.Assignments
            .AsNoTracking()
            .Where(a => a.TechnicianId == _current.UserId && reportIds.Contains(a.ReportId))
            .ToListAsync(ct);
        var assignmentByReport = assignments
            .GroupBy(a => a.ReportId)
            .ToDictionary(
                g => g.Key,
                g => g.OrderByDescending(a => a.IsActive).ThenByDescending(a => a.AssignedAt).First());

        var versions = await _db.Reports
            .AsNoTracking()
            .Where(r => reportIds.Contains(r.Id))
            .Select(r => new { r.Id, r.UpdatedAt })
            .ToDictionaryAsync(r => r.Id, ct);

        var items = page.Items.Select(item =>
        {
            // Seeded demo reports can carry a current assignee without an explicit
            // assignment row. Keep them visible; only real assignments expose ids.
            assignmentByReport.TryGetValue(item.Id, out var assignment);
            var version = versions[item.Id];

            return new AssignmentListItemDto(
                assignment?.Id ?? Guid.Empty,
                item.Id,
                item.ReferenceNumber,
                item.Title,
                item.Status,
                item.Priority,
                item.DueAt,
                item.IsOverdue,
                item.Location.Name,
                item.Location.Building,
                item.Category.Name,
                assignment?.AssignedAt ?? item.SubmittedAt,
                assignment?.AcceptedAt,
                ReportRules.RowVersion(version.UpdatedAt),
                item.HasFeedback,
                item.FeedbackRating);
        }).ToList();

        return new PagedResult<AssignmentListItemDto>(items, page.NextCursor, page.Total);
    }
}

public sealed class GetReportHandler
{
    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IMediaUrlSigner _signer;

    public GetReportHandler(IUniFixDbContext db, ICurrentUser current, IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _signer = signer;
    }

    public Task<ReportDetailDto> HandleAsync(Guid id, CancellationToken ct) =>
        ReportDetailLoader.LoadAsync(_db, _current, _signer, id, ct);
}

public sealed class SubmitReportHandler
{
    private const string Endpoint = "POST /reports";

    private readonly IUniFixDbContext _db;
    private readonly ICurrentUser _current;
    private readonly IReportReferenceGenerator _references;
    private readonly IMediaUrlSigner _signer;

    public SubmitReportHandler(
        IUniFixDbContext db,
        ICurrentUser current,
        IReportReferenceGenerator references,
        IMediaUrlSigner signer)
    {
        _db = db;
        _current = current;
        _references = references;
        _signer = signer;
    }

    public async Task<ReportDetailDto> HandleAsync(
        SubmitReportRequest request,
        string? idempotencyKey,
        CancellationToken ct)
    {
        var universityId = _current.UniversityId
            ?? throw AppException.Forbidden("Only university users can submit reports.");

        var title = (request.Title ?? string.Empty).Trim();
        var description = (request.Description ?? string.Empty).Trim();

        if (title.Length is < 5 or > 160)
            throw AppException.Validation("title", "Title must be between 5 and 160 characters.");
        if (description.Length is < 10 or > 4000)
            throw AppException.Validation("description", "Description must be between 10 and 4000 characters.");

        var requestHash = HashRequest(request);

        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            var existing = await _db.IdempotencyKeys.FirstOrDefaultAsync(
                k => k.UserId == _current.UserId && k.Endpoint == Endpoint && k.Key == idempotencyKey, ct);

            if (existing is not null)
            {
                if (!existing.RequestHash.SequenceEqual(requestHash))
                    throw AppException.Conflict("duplicate_idempotency_key",
                        "This Idempotency-Key was already used with a different request body.");

                if (existing.ResourceId is { } reportId)
                    return await ReportDetailLoader.LoadAsync(_db, _current, _signer, reportId, ct);

                throw AppException.Conflict("duplicate_idempotency_key", "This request is still being processed.");
            }
        }

        var category = await _db.Categories
            .FirstOrDefaultAsync(c => c.Id == request.CategoryId && c.IsActive, ct)
            ?? throw AppException.NotFound("category_not_found", "Category not found.");

        var location = await _db.Locations
            .Include(l => l.Building)
            .FirstOrDefaultAsync(l => l.Id == request.LocationId && l.IsActive, ct)
            ?? throw AppException.NotFound("location_not_found", "Location not found.");

        Guid? qrCodeId = null;
        if (!string.IsNullOrWhiteSpace(request.QrToken))
        {
            var token = NormalizeToken(request.QrToken);
            var hash = Hashing.Sha256(token);
            var qr = await _db.FacilityQrCodes
                .IgnoreQueryFilters()
                .FirstOrDefaultAsync(q => q.TokenHash == hash && q.IsActive, ct);

            if (qr is null)
                throw AppException.Validation("qrToken", "This QR code is not recognised. Scan the label again or choose the room manually.");
            if (qr.LocationId != location.Id)
                throw new AppException(422, "location_mismatch", "The scanned QR code belongs to a different room.");
            qrCodeId = qr.Id;
        }

        var priority = PriorityLevel.Normal;
        if (!string.IsNullOrWhiteSpace(request.Priority) &&
            !Enum.TryParse(request.Priority, ignoreCase: true, out priority))
        {
            throw AppException.Validation("priority", $"Unknown priority '{request.Priority}'.");
        }

        var now = DateTime.UtcNow;
        var capHours = await ReportRules.PriorityCapHoursAsync(_db, universityId, priority, ct);
        var dueAt = now.AddHours(Math.Min(category.SlaHours, capHours));

        var report = new Report
        {
            Id = Guid.NewGuid(),
            UniversityId = universityId,
            ReferenceNumber = await _references.NextAsync(universityId, now.Year, ct),
            ReporterId = _current.UserId,
            LocationId = location.Id,
            CategoryId = category.Id,
            Title = title,
            Description = description,
            Priority = priority,
            Status = ReportStatus.Submitted,
            DueAt = dueAt,
            SubmittedAt = now,
            ReportedVia = string.IsNullOrWhiteSpace(request.QrToken) ? "Manual" : "Qr",
            QrCodeId = qrCodeId,
            CreatedAt = now,
            UpdatedAt = now
        };

        _db.Reports.Add(report);
        _db.ReportHistory.Add(new ReportHistory
        {
            ReportId = report.Id,
            UniversityId = universityId,
            ChangedById = _current.UserId,
            OldStatus = null,
            NewStatus = ReportStatus.Submitted,
            Note = report.ReportedVia == "Qr" ? $"Reported via QR at {location.Code}" : "Reported manually",
            CreatedAt = now
        });

        if (!string.IsNullOrWhiteSpace(idempotencyKey))
        {
            _db.IdempotencyKeys.Add(new IdempotencyKey
            {
                Id = Guid.NewGuid(),
                UserId = _current.UserId,
                Endpoint = Endpoint,
                Key = idempotencyKey!,
                RequestHash = requestHash,
                ResourceId = report.Id,
                CreatedAt = now
            });
        }

        // Admins get one inbox row per new report so the queue has a bell, not just
        // a dashboard number. The reporter never notifies themselves.
        var adminIds = await NotificationFanout.AdminIdsAsync(_db, universityId, ct);
        foreach (var planned in NotificationRules.ForSubmission(report, _current.UserId, adminIds))
        {
            NotificationFanout.Add(_db, report, planned, now);
        }

        await _db.SaveChangesAsync(ct);
        await _db.ReloadAsync(report, ct);

        return await ReportDetailLoader.LoadAsync(_db, _current, _signer, report.Id, ct);
    }

    private static byte[] HashRequest(SubmitReportRequest r) =>
        Hashing.Sha256(string.Join('\u001f',
            r.Title?.Trim() ?? "",
            r.CategoryId.ToString(),
            r.LocationId.ToString(),
            r.Description?.Trim() ?? "",
            r.Priority ?? "",
            r.QrToken ?? ""));

    /// <summary>Accepts a bare token or a scanned URL ending in /f/{token}.</summary>
    private static string NormalizeToken(string raw)
    {
        var value = raw.Trim();
        var marker = value.LastIndexOf("/f/", StringComparison.OrdinalIgnoreCase);
        return marker >= 0 ? value[(marker + 3)..] : value;
    }
}

public static class ReportDetailLoader
{
    public static async Task<ReportDetailDto> LoadAsync(
        IUniFixDbContext db,
        ICurrentUser current,
        IMediaUrlSigner signer,
        Guid id,
        CancellationToken ct)
    {
        var report = await db.Reports
            .Include(r => r.Reporter)
            .Include(r => r.Location).ThenInclude(l => l.Building)
            .Include(r => r.Category)
            .Include(r => r.AssignedDepartment)
            .Include(r => r.CurrentAssignee)
            .Include(r => r.DuplicateOfReport)
            .Include(r => r.Duplicates)
            .Include(r => r.Media)
            .Include(r => r.History).ThenInclude(h => h.ChangedBy)
            .Include(r => r.Feedback)
            .FirstOrDefaultAsync(r => r.Id == id, ct);

        if (report is null || !ReportRules.CanView(current, report))
            throw AppException.NotFound("report_not_found", "Report not found.");

        var now = DateTime.UtcNow;
        var rowVersion = ReportRules.RowVersion(report.UpdatedAt);

        var media = report.Media
            .OrderBy(m => m.CreatedAt)
            .Select(m => new MediaDto(
                m.Id,
                m.Kind.ToString(),
                signer.Sign(m.Id),
                m.ContentType,
                m.ByteSize,
                m.Width,
                m.Height,
                m.UploadedById == current.UserId))
            .ToList();

        var timeline = report.History
            .OrderBy(h => h.CreatedAt).ThenBy(h => h.Id)
            .Select(h => new TimelineEntryDto(
                h.CreatedAt,
                h.OldStatus?.ToString(),
                h.NewStatus.ToString(),
                h.ChangedBy?.FullName,
                h.Note))
            .ToList();

        return new ReportDetailDto(
            report.Id,
            report.ReferenceNumber,
            report.Title,
            report.Description,
            report.Status.ToString(),
            report.Priority.ToString(),
            rowVersion,
            report.SubmittedAt,
            report.FirstResponseAt,
            report.DueAt,
            report.ResolvedAt,
            report.DueAt is not null && report.DueAt < now && !ReportRules.IsTerminal(report.Status),
            new LocationRefDto(report.Location.Id, report.Location.Name, report.Location.Building.Name),
            new CategoryRefDto(report.Category.Id, report.Category.Name, report.Category.Code, report.Category.DefaultPriority.ToString()),
            new UserRefDto(report.Reporter.Id, report.Reporter.FullName),
            report.AssignedDepartment is null ? null : new DepartmentRefDto(report.AssignedDepartment.Id, report.AssignedDepartment.Name),
            report.CurrentAssignee is null ? null : new UserRefDto(report.CurrentAssignee.Id, report.CurrentAssignee.FullName),
            report.ReportedVia,
            media,
            timeline,
            report.Feedback is null
                ? null
                : new FeedbackDto(report.Feedback.Rating, report.Feedback.Comment, report.Feedback.CreatedAt),
            report.DuplicateOfReport is null
                ? null
                : new ReportDuplicateLinkDto(report.DuplicateOfReport.Id, report.DuplicateOfReport.ReferenceNumber, report.DuplicateOfReport.Status.ToString()),
            report.Duplicates
                .OrderByDescending(d => d.SubmittedAt)
                .Select(d => new ReportDuplicateLinkDto(d.Id, d.ReferenceNumber, d.Status.ToString()))
                .ToList());
    }
}
