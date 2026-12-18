namespace UniFix.Domain;

public class University
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty;
    public string Timezone { get; set; } = "Africa/Addis_Ababa";
    public string? LogoKey { get; set; }

    /// <summary>Shared sign-up code community members must present. Null means
    /// community sign-up is closed at this university.</summary>
    public string? JoinCode { get; set; }
    public int UrgentSlaHours { get; set; } = 4;
    public int HighSlaHours { get; set; } = 24;
    public int NormalSlaHours { get; set; } = 72;
    public int LowSlaHours { get; set; } = 168;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }
}

public class User
{
    public Guid Id { get; set; }

    /// <summary>Null only for platform SuperAdmins.</summary>
    public Guid? UniversityId { get; set; }

    /// <summary>Owning department for technicians; null for other roles.</summary>
    public Guid? DepartmentId { get; set; }

    public string FullName { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;

    /// <summary>University-issued membership number (UGR-WSU-1234 for students,
    /// TEA-WSU-0007 for teachers). Null for community workers, technicians and
    /// admins, who sign in with their email address.</summary>
    public string? UniversityIdNumber { get; set; }

    public string? Phone { get; set; }
    public string PasswordHash { get; set; } = string.Empty;
    public string PreferredLanguage { get; set; } = "en";
    public bool IsActive { get; set; } = true;

    /// <summary>Admission gate for self-registered accounts; only
    /// <see cref="ApprovalStatus.Approved"/> accounts can sign in.</summary>
    public ApprovalStatus ApprovalStatus { get; set; } = ApprovalStatus.Approved;

    /// <summary>Admin who admitted a self-registered account.</summary>
    public Guid? ApprovedBy { get; set; }

    public DateTime? ApprovedAt { get; set; }

    public bool MustChangePassword { get; set; }
    public int FailedLoginCount { get; set; }
    public DateTime? LockedUntil { get; set; }
    public DateTime? LastLoginAt { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime UpdatedAt { get; set; }
    public DateTime? DeletedAt { get; set; }

    public University? University { get; set; }
    public ICollection<UserRole> Roles { get; set; } = new List<UserRole>();
}

public class Role
{
    public short Id { get; set; }
    public RoleName Name { get; set; }
    public string? Description { get; set; }

    public ICollection<UserRole> Users { get; set; } = new List<UserRole>();
}

public class UserRole
{
    public Guid UserId { get; set; }
    public short RoleId { get; set; }
    public DateTime GrantedAt { get; set; }

    public User User { get; set; } = null!;
    public Role Role { get; set; } = null!;
}

public class PasswordResetToken
{
    public Guid Id { get; set; }
    public Guid UserId { get; set; }
    public byte[] TokenHash { get; set; } = Array.Empty<byte>();
    public DateTime ExpiresAt { get; set; }
    public DateTime? UsedAt { get; set; }
    public DateTime CreatedAt { get; set; }

    public User User { get; set; } = null!;
}

public class RefreshToken
{
    public Guid Id { get; set; }
    public Guid UserId { get; set; }
    public byte[] TokenHash { get; set; } = Array.Empty<byte>();
    public DateTime ExpiresAt { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? RevokedAt { get; set; }
    public Guid? ReplacedBy { get; set; }
    public string? UserAgent { get; set; }
    public string? IpAddress { get; set; }

    public User User { get; set; } = null!;
}
