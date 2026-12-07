using Microsoft.EntityFrameworkCore;
using UniFix.Domain;

namespace UniFix.Application.Abstractions;

public interface IUniFixDbContext
{
    DbSet<University> Universities { get; }
    DbSet<User> Users { get; }
    DbSet<Role> Roles { get; }
    DbSet<UserRole> UserRoles { get; }
    DbSet<RefreshToken> RefreshTokens { get; }
    DbSet<PasswordResetToken> PasswordResetTokens { get; }
    DbSet<Department> Departments { get; }
    DbSet<Building> Buildings { get; }
    DbSet<Location> Locations { get; }
    DbSet<FacilityQrCode> FacilityQrCodes { get; }
    DbSet<Category> Categories { get; }
    DbSet<Report> Reports { get; }
    DbSet<ReportMedia> ReportMedia { get; }
    DbSet<ReportHistory> ReportHistory { get; }
    DbSet<Assignment> Assignments { get; }
    DbSet<WorkUpdate> WorkUpdates { get; }
    DbSet<Notification> Notifications { get; }
    DbSet<NotificationOutbox> NotificationOutbox { get; }
    DbSet<DeviceToken> DeviceTokens { get; }
    DbSet<CategoryDepartment> CategoryDepartments { get; }
    DbSet<IdempotencyKey> IdempotencyKeys { get; }
    DbSet<Feedback> Feedbacks { get; }

    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);

    /// <summary>
    /// Refreshes a tracked entity from the database. Needed after writes to tables
    /// whose updated_at is maintained by a trigger rather than by the application.
    /// </summary>
    Task ReloadAsync<TEntity>(TEntity entity, CancellationToken cancellationToken = default)
        where TEntity : class;
}

public interface ITenantProvider
{
    /// <summary>Guid.Empty when the request is anonymous or the user is a SuperAdmin.</summary>
    Guid UniversityId { get; }
}

public interface ICurrentUser
{
    Guid UserId { get; }
    Guid? UniversityId { get; }
    IReadOnlyList<RoleName> Roles { get; }
    bool IsInRole(RoleName role);
}

public interface IPasswordHasher
{
    bool Verify(string password, string hash);
    string Hash(string password);
}

public interface ITokenService
{
    string CreateAccessToken(User user, IReadOnlyCollection<RoleName> roles, DateTime now);
    (string Token, byte[] Hash) CreateRefreshToken();
    byte[] HashRefreshToken(string token);
    int AccessTokenSeconds { get; }
    int RefreshTokenDays { get; }
}

public interface IReportReferenceGenerator
{
    Task<string> NextAsync(Guid universityId, int year, CancellationToken cancellationToken);
}

/// <summary>Public origin used when encoding the scanned <c>/f/{token}</c> URL.</summary>
public sealed class AppUrlOptions
{
    public string BaseUrl { get; set; } = "http://localhost:5173";
}

public sealed record QrLabelData(
    string Token,
    string LocationName,
    string LocationCode,
    string BuildingName,
    string UniversityName,
    string PublicBaseUrl);

/// <summary>Renders the printable A6 door label. Implemented with QuestPDF + QRCoder.</summary>
public interface IQrLabelService
{
    byte[] Create(QrLabelData data);
}

/// <summary>Result of validating, orienting and downscaling an uploaded photo.</summary>
public sealed record ProcessedReportImage(
    byte[] Bytes,
    string ContentType,
    int Width,
    int Height);

/// <summary>
/// Sniffs magic bytes (never the declared content type), rejects oversized images,
/// strips metadata, auto-orients and re-encodes to a bounded JPEG.
/// </summary>
public interface IReportImageProcessor
{
    ProcessedReportImage Process(byte[] bytes);
}

/// <summary>Options for short-lived, HMAC-signed media URLs.</summary>
public sealed class MediaUrlOptions
{
    public string SigningKey { get; set; } = "dev-only-media-signing-key-change-me-please-32+chars";
    public int ExpirySeconds { get; set; } = 600;
}

/// <summary>
/// Creates and verifies unguessable, time-limited URLs so a browser can load a photo
/// with a plain &lt;img&gt; tag while the API keeps the owning report access-controlled.
/// </summary>
public interface IMediaUrlSigner
{
    string Sign(Guid mediaId);
    bool Verify(Guid mediaId, long expires, string signature);
}
