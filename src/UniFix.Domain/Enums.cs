namespace UniFix.Domain;

/// <summary>PostgreSQL enum: user_role</summary>
public enum RoleName
{
    Student,
    Technician,
    Admin,
    SuperAdmin,
    Teacher,
    CommunityWorker
}

/// <summary>users.approval_status (plain text column, not a PostgreSQL enum).
/// Only an account in the <see cref="Approved"/> state can obtain a token.</summary>
public enum ApprovalStatus
{
    Approved,
    Pending,
    Rejected
}

/// <summary>PostgreSQL enum: report_status</summary>
public enum ReportStatus
{
    Submitted,
    UnderReview,
    Assigned,
    InProgress,
    OnHold,
    PendingVerification,
    Resolved,
    Rejected,
    Reopened,
    Withdrawn
}

/// <summary>PostgreSQL enum: priority_level</summary>
public enum PriorityLevel
{
    Low,
    Normal,
    High,
    Urgent
}

/// <summary>PostgreSQL enum: location_type</summary>
public enum LocationType
{
    Building,
    Floor,
    Room,
    Facility
}

/// <summary>PostgreSQL enum: media_kind</summary>
public enum MediaKind
{
    Problem,
    Completion
}

/// <summary>PostgreSQL enum: work_update_type</summary>
public enum WorkUpdateType
{
    Note,
    StatusChange,
    Hold,
    Resume
}

/// <summary>PostgreSQL enum: notification_type</summary>
public enum NotificationType
{
    ReportSubmitted,
    ReportAssigned,
    StatusChanged,
    ReportResolved,
    ReportRejected,
    NewComment
}
