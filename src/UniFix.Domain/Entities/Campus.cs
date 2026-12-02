namespace UniFix.Domain;

public class Department : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty;
    public string? Email { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }
}

public class Building : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty;
    public string? AddressNote { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }

    public ICollection<Location> Locations { get; set; } = new List<Location>();
}

public class Location : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public Guid BuildingId { get; set; }
    public Guid? ParentLocationId { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty;
    public LocationType Type { get; set; } = LocationType.Room;
    public string? FloorLabel { get; set; }
    public string? Description { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }

    public Building Building { get; set; } = null!;
    public Location? ParentLocation { get; set; }
}

public class FacilityQrCode : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid LocationId { get; set; }
    public Guid UniversityId { get; set; }
    public byte[] TokenHash { get; set; } = Array.Empty<byte>();
    public string TokenHint { get; set; } = string.Empty;
    public string? Label { get; set; }

    /// <summary>
    /// The A6 label rendered when the code was issued. The raw token is never stored,
    /// but the printable label must remain available for reprinting without exposing it
    /// through an API response. Admin/tenant scoped.
    /// </summary>
    public byte[]? LabelPdf { get; set; }

    public bool IsActive { get; set; } = true;
    public Guid? CreatedBy { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? RevokedAt { get; set; }
    public Guid? RevokedBy { get; set; }
    public string? RevokeReason { get; set; }

    public Location Location { get; set; } = null!;
}

public class Category : ITenantEntity
{
    public Guid Id { get; set; }
    public Guid UniversityId { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty;
    public PriorityLevel DefaultPriority { get; set; } = PriorityLevel.Normal;
    public int SlaHours { get; set; } = 72;
    public int SortOrder { get; set; }
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }
}
