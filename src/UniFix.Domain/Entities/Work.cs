namespace UniFix.Domain;

public class Report : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public string ReferenceNumber { get; set; } = string.Empty;

    public Guid ReporterId { get; set; }
    public Guid LocationId { get; set; }
    public Guid CategoryId { get; set; }

    public string Title { get; set; } = string.Empty;
    public string Description { get; set; } = string.Empty;
    public PriorityLevel Priority { get; set; } = PriorityLevel.Normal;
    public ReportStatus Status { get; set; } = ReportStatus.Submitted;

    public Guid? AssignedDepartmentId { get; set; }
    public Guid? CurrentAssigneeId { get; set; }
    public Guid? DuplicateOfReportId { get; set; }

    public DateTime? DueAt { get; set; }
    public DateTime SubmittedAt { get; set; }
    public DateTime? FirstResponseAt { get; set; }
    public DateTime? ResolvedAt { get; set; }
    public DateTime? ClosedAt { get; set; }

    public string? RejectionReason { get; set; }
    public string? HoldReason { get; set; }
    public int ReopenedCount { get; set; }

    /// <summary>'Manual' or 'Qr'.</summary>
    public string ReportedVia { get; set; } = "Manual";
    public Guid? QrCodeId { get; set; }

    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }

    public User Reporter { get; set; } = null!;
    public Location Location { get; set; } = null!;
    public Category Category { get; set; } = null!;
    public Department? AssignedDepartment { get; set; }
    public User? CurrentAssignee { get; set; }
    public Report? DuplicateOfReport { get; set; }
    public ICollection<Report> Duplicates { get; set; } = new List<Report>();

    public ICollection<ReportMedia> Media { get; set; } = new List<ReportMedia>();
    public ICollection<ReportHistory> History { get; set; } = new List<ReportHistory>();
    public Feedback? Feedback { get; set; }
}

public class ReportMedia : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public Guid ReportId { get; set; }
    public Guid? WorkUpdateId { get; set; }
    public WorkUpdate? WorkUpdate { get; set; }
    public Guid UploadedById { get; set; }
    public MediaKind Kind { get; set; }
    public string StorageKey { get; set; } = string.Empty;
    public string ContentType { get; set; } = "image/jpeg";
    public int ByteSize { get; set; }
    public int? Width { get; set; }
    public int? Height { get; set; }
    public byte[] Sha256 { get; set; } = Array.Empty<byte>();
    public DateTime CreatedAt { get; set; }

    public Report Report { get; set; } = null!;
}

public class ReportHistory : ITenantEntity
{
    public long Id { get; set; }
    public Guid ReportId { get; set; }
    public Guid UniversityId { get; set; }
    public Guid? ChangedById { get; set; }
    public ReportStatus? OldStatus { get; set; }
    public ReportStatus NewStatus { get; set; }
    public string? Note { get; set; }
    public DateTime CreatedAt { get; set; }

    public Report Report { get; set; } = null!;
    public User? ChangedBy { get; set; }
}

/// <summary>One satisfaction record per report, submitted by the reporter after resolution.</summary>
public class Feedback
{
    public Guid Id { get; set; }
    public Guid ReportId { get; set; }
    public Guid StudentId { get; set; }
    public int Rating { get; set; }
    public string? Comment { get; set; }
    public DateTime CreatedAt { get; set; }

    public Report Report { get; set; } = null!;
    public User Student { get; set; } = null!;
}

/// <summary>An active assignment is the authoritative "who owns this job" record.
/// At most one row per report may be active (ux_assignments_one_active).</summary>
public class Assignment : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public Guid ReportId { get; set; }
    public Guid DepartmentId { get; set; }
    public Guid TechnicianId { get; set; }
    public Guid AssignedById { get; set; }
    public string? Note { get; set; }
    public DateTime AssignedAt { get; set; }
    public DateTime? AcceptedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public bool IsActive { get; set; } = true;
    public string? EndReason { get; set; }

    public Report Report { get; set; } = null!;
    public Department Department { get; set; } = null!;
    public User Technician { get; set; } = null!;
    public User AssignedBy { get; set; } = null!;
}

/// <summary>
/// Internal technician work log. The database table already exists in db/schema.sql;
/// this entity makes it available to the application layer.
/// </summary>
public class WorkUpdate : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public Guid ReportId { get; set; }
    public Guid AssignmentId { get; set; }
    public Guid AuthorId { get; set; }

    public WorkUpdateType Type { get; set; } = WorkUpdateType.Note;
    public string Description { get; set; } = string.Empty;
    public ReportStatus? StatusFrom { get; set; }
    public ReportStatus? StatusTo { get; set; }
    public int? MinutesSpent { get; set; }
    public bool IsInternal { get; set; } = true;
    public DateTime CreatedAt { get; set; }

    public Report Report { get; set; } = null!;
    public Assignment Assignment { get; set; } = null!;
    public User Author { get; set; } = null!;
}

public class Notification : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public Guid UserId { get; set; }
    public Guid? ReportId { get; set; }
    public NotificationType Type { get; set; }
    public string Title { get; set; } = string.Empty;
    public string Body { get; set; } = string.Empty;
    public bool IsRead { get; set; }
    public DateTime? ReadAt { get; set; }
    public DateTime CreatedAt { get; set; }

    public User User { get; set; } = null!;
    public Report? Report { get; set; }
}

/// <summary>Durable per-channel notification delivery queue.</summary>
public class NotificationOutbox
{
    public long Id { get; set; }
    public Guid NotificationId { get; set; }
    public string Channel { get; set; } = "Push";
    public string Status { get; set; } = "Pending";
    public int Attempts { get; set; }
    public DateTime NextAttemptAt { get; set; }
    public DateTime? SentAt { get; set; }
    public string? LastError { get; set; }

    public Notification Notification { get; set; } = null!;
}

/// <summary>FCM registration token for one signed-in user/device.</summary>
public class DeviceToken : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public Guid UserId { get; set; }
    public string Platform { get; set; } = "android";
    public string Token { get; set; } = string.Empty;
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }
    public DateTime LastSeenAt { get; set; }
    public DateTime? RevokedAt { get; set; }
}


/// <summary>Default routing of a category to its owning department.</summary>
public class CategoryDepartment
{
    public Guid CategoryId { get; set; }
    public Guid DepartmentId { get; set; }
    public bool IsDefault { get; set; }

    public Category Category { get; set; } = null!;
    public Department Department { get; set; } = null!;
}

/// <summary>
/// Stores the (user, endpoint, key) triple for POST /reports so a retried submission
/// returns the original report instead of creating a duplicate.
/// </summary>
public class IdempotencyKey
{
    public Guid Id { get; set; }
    public Guid UserId { get; set; }
    public string Endpoint { get; set; } = string.Empty;
    public string Key { get; set; } = string.Empty;
    public byte[] RequestHash { get; set; } = Array.Empty<byte>();
    public Guid? ResourceId { get; set; }
    public DateTime CreatedAt { get; set; }
}
