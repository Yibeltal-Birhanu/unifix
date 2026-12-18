namespace UniFix.Contracts;

// ---------------------------------------------------------------- common

public sealed record PagedResult<T>(IReadOnlyList<T> Items, string? NextCursor, int Total);

// ---------------------------------------------------------------- auth

/// <summary>
/// <c>Identifier</c> is a university membership number (UGR-WSU-0001) or an email
/// address. <c>Email</c> is kept so clients built before membership-number sign-in
/// keep working; the handler prefers <c>Identifier</c> when both are sent.
/// </summary>
public sealed record LoginRequest(string? Email, string? Password, string? Identifier = null);

public sealed record RefreshRequest(string RefreshToken);

public sealed record LogoutRequest(string? RefreshToken);

public sealed record UniversityRefDto(Guid Id, string Name, string Code);

public sealed record UserDto(Guid Id, string FullName, string Email, IReadOnlyList<string> Roles, UniversityRefDto? University);

public sealed record AuthResponse(string AccessToken, int ExpiresIn, string RefreshToken, UserDto User);

// ---------------------------------------------------------------- identity admin

/// <summary>
/// <c>Role</c> is one of Student, Teacher or CommunityWorker — the three kinds of
/// university member that may create their own account. The account is always
/// created Pending and receives no tokens until an admin approves it.
/// </summary>
public sealed record RegisterRequest(
    string FullName,
    string Email,
    string Password,
    string? UniversityIdNumber,
    string UniversityCode,
    string Role,
    string? JoinCode = null);

/// <summary>Returned with 202 Accepted. <c>ApprovalStatus</c> is always Pending.</summary>
public sealed record RegisterResponse(string ApprovalStatus, string Message);

public sealed record ForgotPasswordRequest(string Email, string? UniversityCode);

/// <summary>The token is populated only when Identity:ReturnResetTokenInResponse is
/// enabled (local development). Production delivers it out of band and returns null.</summary>
public sealed record ForgotPasswordResponse(string? Token);

public sealed record ResetPasswordRequest(string Token, string NewPassword);

public sealed record ChangePasswordRequest(string CurrentPassword, string NewPassword);

public sealed record CreateUserRequest(
    string FullName,
    string Email,
    string Password,
    IReadOnlyList<string> Roles,
    string? UniversityIdNumber,
    string? Phone,
    Guid? UniversityId,
    Guid? DepartmentId = null);

public sealed record UpdateUserRequest(
    string? FullName,
    string? Phone,
    bool? IsActive,
    IReadOnlyList<string>? Roles,
    string? NewPassword,
    Guid? DepartmentId = null);

public sealed record UserDetailDto(
    Guid Id,
    string FullName,
    string Email,
    IReadOnlyList<string> Roles,
    bool IsActive,
    bool MustChangePassword,
    int FailedLoginCount,
    DateTime? LockedUntil,
    DateTime? LastLoginAt,
    UniversityRefDto? University,
    Guid? DepartmentId,
    string? UniversityIdNumber = null,
    string? ApprovalStatus = null,
    DateTime? ApprovedAt = null);

public sealed record CreateUniversityRequest(string Name, string Code, string? Timezone);

public sealed record UniversityDto(
    Guid Id, string Name, string Code, string Timezone, bool IsActive, DateTime CreatedAt);

// ---------------------------------------------------------------- facilities

public sealed record BuildingRefDto(Guid Id, string Name, string Code);

public sealed record CategoryRefDto(Guid Id, string Name, string Code, string DefaultPriority);

public sealed record FacilityDto(
    Guid LocationId,
    string Name,
    string Code,
    string Type,
    string? Floor,
    BuildingRefDto Building,
    UniversityRefDto University,
    IReadOnlyList<CategoryRefDto> Categories);

public sealed record BuildingDto(
    Guid Id, string Name, string Code, string? AddressNote, bool IsActive);

public sealed record LocationDto(
    Guid Id,
    Guid BuildingId,
    string BuildingName,
    Guid? ParentLocationId,
    string Name,
    string Code,
    string Type,
    string? FloorLabel,
    bool IsActive,
    bool HasActiveQr);

public sealed record CreateBuildingRequest(string Name, string Code, string? AddressNote);

public sealed record UpdateBuildingRequest(string? Name, string? Code, string? AddressNote, bool? IsActive);

public sealed record CreateLocationRequest(
    Guid BuildingId,
    Guid? ParentLocationId,
    string Name,
    string Code,
    string Type,
    string? FloorLabel,
    string? Description);

public sealed record UpdateLocationRequest(
    string? Name,
    string? FloorLabel,
    string? Description,
    bool? IsActive);

public sealed record QrSummaryDto(
    Guid QrCodeId,
    string TokenHint,
    DateTime CreatedAt,
    DateTime? RevokedAt,
    string? RevokeReason);

// ---------------------------------------------------------------- reports

public sealed record SubmitReportRequest(
    string Title,
    Guid CategoryId,
    Guid LocationId,
    string Description,
    string? Priority,
    string? QrToken);

public sealed record LocationRefDto(Guid Id, string Name, string Building);

public sealed record UserRefDto(Guid Id, string FullName);

public sealed record DepartmentRefDto(Guid Id, string Name);

public sealed record ReportListItemDto(
    Guid Id,
    string ReferenceNumber,
    string Title,
    string Status,
    string Priority,
    DateTime SubmittedAt,
    DateTime? DueAt,
    bool IsOverdue,
    LocationRefDto Location,
    CategoryRefDto Category,
    UserRefDto? Assignee,
    DepartmentRefDto? Department,
    string? RowVersion = null,
    bool HasFeedback = false,
    int? FeedbackRating = null);

public sealed record MediaDto(
    Guid Id,
    string Kind,
    string Url,
    string ContentType,
    int ByteSize,
    int? Width,
    int? Height,
    bool UploadedByMe = false);

public sealed record TimelineEntryDto(DateTime At, string? OldStatus, string NewStatus, string? By, string? Note);

/// <summary>Non-blocking warning that an open report already exists for this room + category.</summary>
public sealed record DuplicateHintDto(
    bool HasOpenReport,
    int OpenCount,
    string? LatestReferenceNumber,
    DateTime? LatestSubmittedAt);

public sealed record MarkDuplicateRequest(Guid MasterReportId, string? Note, string RowVersion);

public sealed record ReportDuplicateLinkDto(Guid Id, string ReferenceNumber, string Status);

public sealed record ReportDetailDto(
    Guid Id,
    string ReferenceNumber,
    string Title,
    string Description,
    string Status,
    string Priority,
    string RowVersion,
    DateTime SubmittedAt,
    DateTime? FirstResponseAt,
    DateTime? DueAt,
    DateTime? ResolvedAt,
    bool IsOverdue,
    LocationRefDto Location,
    CategoryRefDto Category,
    UserRefDto Reporter,
    DepartmentRefDto? Department,
    UserRefDto? Assignee,
    string ReportedVia,
    IReadOnlyList<MediaDto> Media,
    IReadOnlyList<TimelineEntryDto> Timeline,
    FeedbackDto? Feedback,
    ReportDuplicateLinkDto? DuplicateOf = null,
    IReadOnlyList<ReportDuplicateLinkDto>? Duplicates = null);

public sealed record FeedbackDto(int Rating, string? Comment, DateTime CreatedAt);

public sealed record SubmitFeedbackRequest(int Rating, string? Comment);

public sealed record DepartmentDto(
    Guid Id,
    string Name,
    string Code,
    string? Email = null,
    bool IsActive = true,
    int TechnicianCount = 0,
    int OpenReportCount = 0,
    IReadOnlyList<Guid>? DefaultCategoryIds = null);

public sealed record CreateDepartmentRequest(string Name, string Code, string? Email);

public sealed record UpdateDepartmentRequest(
    string? Name,
    string? Code,
    string? Email,
    bool? IsActive);

public sealed record CategorySettingDto(
    Guid Id,
    string Name,
    string Code,
    string DefaultPriority,
    int SlaHours,
    int SortOrder,
    bool IsActive,
    Guid? DefaultDepartmentId,
    string? DefaultDepartmentName);

public sealed record CreateCategoryRequest(
    string Name,
    string Code,
    string DefaultPriority,
    int SlaHours,
    int SortOrder = 0,
    Guid? DefaultDepartmentId = null);

public sealed record UpdateCategoryRequest(
    string? Name,
    string? Code,
    string? DefaultPriority,
    int? SlaHours,
    int? SortOrder,
    bool? IsActive,
    Guid? DefaultDepartmentId = null,
    bool ClearDefaultDepartment = false);

public sealed record SetCategoryDefaultDepartmentRequest(Guid? DepartmentId);

public sealed record UniversitySettingsDto(
    Guid Id,
    string Name,
    string Code,
    string Timezone,
    bool IsActive,
    DateTime CreatedAt,
    DateTime UpdatedAt,
    int ActiveDepartmentsCount,
    int ActiveCategoriesCount,
    int ActiveBuildingsCount,
    int ActiveLocationsCount,
    int UrgentSlaHours = 4,
    int HighSlaHours = 24,
    int NormalSlaHours = 72,
    int LowSlaHours = 168,
    string? JoinCode = null);

public sealed record UpdateUniversitySettingsRequest(
    string? Name,
    string? Code = null,
    string? Timezone = null,
    int? UrgentSlaHours = null,
    int? HighSlaHours = null,
    int? NormalSlaHours = null,
    int? LowSlaHours = null,
    /// <summary>Null leaves the code unchanged; an empty string closes community
    /// sign-up; otherwise the new published code.</summary>
    string? JoinCode = null);

public sealed record AssignReportRequest(
    Guid TechnicianId,
    Guid? DepartmentId,
    string? Priority,
    string? Note,
    string? RowVersion);

/// <summary>
/// <c>To</c> is the documented field name; <c>Status</c> is kept for older clients.
/// </summary>
public sealed record ChangeStatusRequest(
    string? Status,
    string? Note,
    string? RowVersion,
    IReadOnlyList<Guid>? EvidenceMediaIds = null,
    string? To = null);

/// <summary>
/// Admin verification decision. The decision itself comes from the route, never from
/// the client body, so a caller cannot turn a verification into another transition.
/// </summary>
public sealed record VerificationDecisionRequest(string? Note, string? RowVersion);

// ---------------------------------------------------------------- work log

/// <summary>Internal technician note. The author is always taken from the bearer token.</summary>
public sealed record CreateWorkUpdateRequest(string Description);

/// <summary>Time log entry; the description is optional because the minutes are the value.</summary>
public sealed record LogWorkTimeRequest(int Minutes, string? Description);

public sealed record WorkUpdateDto(
    Guid Id,
    string Type,
    string Description,
    string? StatusFrom,
    string? StatusTo,
    int? MinutesSpent,
    bool IsInternal,
    DateTime CreatedAt,
    UserRefDto Author);

/// <summary>Technician task-list entry. The assignment id is the stable task key.</summary>
public sealed record AssignmentListItemDto(
    Guid AssignmentId,
    Guid ReportId,
    string ReferenceNumber,
    string Title,
    string Status,
    string Priority,
    DateTime? DueAt,
    bool IsOverdue,
    string LocationName,
    string BuildingName,
    string CategoryName,
    DateTime AssignedAt,
    DateTime? AcceptedAt,
    string RowVersion,
    bool HasFeedback = false,
    int? FeedbackRating = null);

public sealed record AcceptTaskRequest(string? RowVersion);

public sealed record HoldTaskRequest(string? Note, string? RowVersion);

public sealed record ResumeTaskRequest(string? Note, string? RowVersion);

public sealed record SubmitForVerificationRequest(
    IReadOnlyList<Guid>? EvidenceMediaIds,
    string? Note,
    string? RowVersion);

public sealed record SetPriorityRequest(string Priority, string Reason, string? RowVersion);

public sealed record WithdrawReportRequest(string? RowVersion);

public sealed record CreateQrResponse(string Token, string QrUrl, Guid QrCodeId);

public sealed record QrLabelDto(Guid LocationId, string LocationName, string LocationCode, string BuildingName, bool HasActiveCode);

public sealed record NotificationDto(
    Guid Id,
    string Type,
    string Title,
    string Body,
    Guid? ReportId,
    string? ReportReference,
    bool IsRead,
    DateTime CreatedAt);

public sealed record UnreadCountDto(int Count);

public sealed record PushTokenRequest(string Token, string Platform = "android");
