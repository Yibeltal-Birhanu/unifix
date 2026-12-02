namespace UniFix.Domain;

/// <summary>
/// Marker for rows that belong to exactly one university. The DbContext applies a
/// global query filter on every implementation, and the schema enforces the same
/// boundary with composite foreign keys.
/// </summary>
public interface ITenantEntity
{
    Guid UniversityId { get; set; }
}
