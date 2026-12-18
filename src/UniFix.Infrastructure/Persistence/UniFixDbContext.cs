using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Domain;

namespace UniFix.Infrastructure.Persistence;

public sealed class UniFixDbContext : DbContext, IUniFixDbContext
{
    private readonly ITenantProvider _tenant;

    public UniFixDbContext(DbContextOptions<UniFixDbContext> options, ITenantProvider tenant)
        : base(options)
    {
        _tenant = tenant;
    }

    public DbSet<University> Universities => Set<University>();
    public DbSet<User> Users => Set<User>();
    public DbSet<Role> Roles => Set<Role>();
    public DbSet<UserRole> UserRoles => Set<UserRole>();
    public DbSet<RefreshToken> RefreshTokens => Set<RefreshToken>();
    public DbSet<PasswordResetToken> PasswordResetTokens => Set<PasswordResetToken>();
    public DbSet<Department> Departments => Set<Department>();
    public DbSet<Building> Buildings => Set<Building>();
    public DbSet<Location> Locations => Set<Location>();
    public DbSet<FacilityQrCode> FacilityQrCodes => Set<FacilityQrCode>();
    public DbSet<Category> Categories => Set<Category>();
    public DbSet<Report> Reports => Set<Report>();
    public DbSet<ReportMedia> ReportMedia => Set<ReportMedia>();
    public DbSet<ReportHistory> ReportHistory => Set<ReportHistory>();
    public DbSet<Assignment> Assignments => Set<Assignment>();
    public DbSet<WorkUpdate> WorkUpdates => Set<WorkUpdate>();
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<NotificationOutbox> NotificationOutbox => Set<NotificationOutbox>();
    public DbSet<DeviceToken> DeviceTokens => Set<DeviceToken>();
    public DbSet<CategoryDepartment> CategoryDepartments => Set<CategoryDepartment>();
    public DbSet<IdempotencyKey> IdempotencyKeys => Set<IdempotencyKey>();
    public DbSet<Feedback> Feedbacks => Set<Feedback>();

    public Task ReloadAsync<TEntity>(TEntity entity, CancellationToken cancellationToken = default)
        where TEntity : class => Entry(entity).ReloadAsync(cancellationToken);

    protected override void OnModelCreating(ModelBuilder b)
    {
        // PostgreSQL enum columns are mapped as strings; EnableUnmappedTypes on
        // the data source lets Npgsql read them as text.

        b.Entity<University>(e =>
        {
            e.ToTable("universities");
            e.HasKey(x => x.Id);
        });

        b.Entity<User>(e =>
        {
            e.ToTable("users");
            e.HasKey(x => x.Id);
            e.Property(x => x.Email).HasColumnType("citext");
            e.Property(x => x.DepartmentId).HasColumnName("department_id");
            // Stored as text ('Approved' | 'Pending' | 'Rejected'), not an int.
            e.Property(x => x.ApprovalStatus).HasConversion<string>();
            e.HasOne(x => x.University).WithMany().HasForeignKey(x => x.UniversityId);
            e.HasMany(x => x.Roles).WithOne(r => r.User).HasForeignKey(r => r.UserId);
        });

        b.Entity<Role>(e =>
        {
            e.ToTable("roles");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).ValueGeneratedNever();
            e.Property(x => x.Name).HasColumnType("user_role").HasConversion<string>();
        });

        b.Entity<UserRole>(e =>
        {
            e.ToTable("user_roles");
            e.HasKey(x => new { x.UserId, x.RoleId });
            e.HasOne(x => x.Role).WithMany(r => r.Users).HasForeignKey(x => x.RoleId);
        });

        b.Entity<RefreshToken>(e =>
        {
            e.ToTable("refresh_tokens");
            e.HasKey(x => x.Id);
            e.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId);
            e.HasIndex(x => x.TokenHash).IsUnique();
            // Not populated by the prototype; the DB column is inet, not text.
            e.Ignore(x => x.IpAddress);
        });

        b.Entity<PasswordResetToken>(e =>
        {
            e.ToTable("password_reset_tokens");
            e.HasKey(x => x.Id);
            e.HasIndex(x => x.TokenHash).IsUnique();
            e.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId);
        });

        b.Entity<Department>(e =>
        {
            e.ToTable("departments");
            e.HasKey(x => x.Id);
            e.Property(x => x.Email).HasColumnType("citext");
        });

        b.Entity<Building>(e =>
        {
            e.ToTable("buildings");
            e.HasKey(x => x.Id);
        });

        b.Entity<Location>(e =>
        {
            e.ToTable("locations");
            e.HasKey(x => x.Id);
            e.Property(x => x.Type).HasColumnType("location_type").HasConversion<string>();
            e.HasOne(x => x.Building).WithMany(x => x.Locations).HasForeignKey(x => x.BuildingId);
            e.HasOne(x => x.ParentLocation).WithMany().HasForeignKey(x => x.ParentLocationId);
        });

        b.Entity<FacilityQrCode>(e =>
        {
            e.ToTable("facility_qr_codes");
            e.HasKey(x => x.Id);
            e.HasOne(x => x.Location).WithMany().HasForeignKey(x => x.LocationId);
            e.HasIndex(x => x.TokenHash).IsUnique();
            e.Property(x => x.LabelPdf).IsRequired(false);
        });

        b.Entity<Category>(e =>
        {
            e.ToTable("categories");
            e.HasKey(x => x.Id);
            e.Property(x => x.DefaultPriority).HasColumnType("priority_level").HasConversion<string>();
        });

        b.Entity<Report>(e =>
        {
            e.ToTable("reports");
            e.HasKey(x => x.Id);
            e.Property(x => x.Status).HasColumnType("report_status").HasConversion<string>();
            e.Property(x => x.Priority).HasColumnType("priority_level").HasConversion<string>();

            e.HasOne(x => x.Reporter).WithMany().HasForeignKey(x => x.ReporterId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Location).WithMany().HasForeignKey(x => x.LocationId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Category).WithMany().HasForeignKey(x => x.CategoryId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.AssignedDepartment).WithMany().HasForeignKey(x => x.AssignedDepartmentId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.CurrentAssignee).WithMany().HasForeignKey(x => x.CurrentAssigneeId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.DuplicateOfReport).WithMany(x => x.Duplicates)
                .HasForeignKey(x => x.DuplicateOfReportId)
                .OnDelete(DeleteBehavior.Restrict);

            e.HasMany(x => x.Media).WithOne(m => m.Report).HasForeignKey(m => m.ReportId);
            e.HasMany(x => x.History).WithOne(h => h.Report).HasForeignKey(h => h.ReportId);
        });

        b.Entity<ReportMedia>(e =>
        {
            e.ToTable("report_media");
            e.HasKey(x => x.Id);
            e.Property(x => x.Kind).HasColumnType("media_kind").HasConversion<string>();
            e.HasOne(x => x.WorkUpdate).WithMany()
                .HasForeignKey(x => x.WorkUpdateId)
                .OnDelete(DeleteBehavior.SetNull);
        });

        b.Entity<ReportHistory>(e =>
        {
            e.ToTable("report_history");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).ValueGeneratedOnAdd();
            e.Property(x => x.OldStatus).HasColumnType("report_status").HasConversion<string>();
            e.Property(x => x.NewStatus).HasColumnType("report_status").HasConversion<string>();
            e.HasOne(x => x.ChangedBy).WithMany().HasForeignKey(x => x.ChangedById);
        });

        b.Entity<Assignment>(e =>
        {
            e.ToTable("assignments");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).ValueGeneratedOnAdd();
            e.HasOne(x => x.Report).WithMany().HasForeignKey(x => x.ReportId)
                .OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Department).WithMany().HasForeignKey(x => x.DepartmentId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Technician).WithMany().HasForeignKey(x => x.TechnicianId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.AssignedBy).WithMany().HasForeignKey(x => x.AssignedById)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        });

        b.Entity<WorkUpdate>(e =>
        {
            e.ToTable("work_updates");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).ValueGeneratedOnAdd();
            e.Property(x => x.Type).HasColumnType("work_update_type").HasConversion<string>();
            e.Property(x => x.StatusFrom).HasColumnType("report_status").HasConversion<string>();
            e.Property(x => x.StatusTo).HasColumnType("report_status").HasConversion<string>();

            e.HasOne(x => x.Report).WithMany().HasForeignKey(x => x.ReportId)
                .OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Assignment).WithMany().HasForeignKey(x => x.AssignmentId)
                .OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Author).WithMany().HasForeignKey(x => x.AuthorId)
                .OnDelete(DeleteBehavior.Restrict);
            e.HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        });

        b.Entity<Notification>(e =>
        {
            e.ToTable("notifications");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).ValueGeneratedOnAdd();
            e.Property(x => x.Type).HasColumnType("notification_type").HasConversion<string>();
            e.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId)
                .OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Report).WithMany().HasForeignKey(x => x.ReportId);
            e.HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        });

        b.Entity<NotificationOutbox>(e =>
        {
            e.ToTable("notification_outbox");
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).ValueGeneratedOnAdd();
            e.Property(x => x.Channel).HasColumnType("outbox_channel").HasConversion<string>();
            e.Property(x => x.Status).HasColumnType("outbox_status").HasConversion<string>();
            e.HasOne(x => x.Notification)
                .WithMany()
                .HasForeignKey(x => x.NotificationId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        b.Entity<DeviceToken>(e =>
        {
            e.ToTable("device_tokens");
            e.HasKey(x => x.Id);
            e.HasIndex(x => x.Token).IsUnique();
        });

        b.Entity<CategoryDepartment>(e =>
        {
            e.ToTable("category_departments");
            e.HasKey(x => new { x.CategoryId, x.DepartmentId });
            e.HasOne(x => x.Category).WithMany().HasForeignKey(x => x.CategoryId);
            e.HasOne(x => x.Department).WithMany().HasForeignKey(x => x.DepartmentId);
            // No university_id column: inherit tenancy from the category.
            e.HasQueryFilter(x => x.Category.UniversityId == _tenant.UniversityId);
        });

        b.Entity<Feedback>(e =>
        {
            e.ToTable("feedback");
            e.HasKey(x => x.Id);
            e.HasIndex(x => x.ReportId).IsUnique();
            e.HasOne(x => x.Report).WithOne(x => x.Feedback).HasForeignKey<Feedback>(x => x.ReportId)
                .OnDelete(DeleteBehavior.Cascade);
            e.HasOne(x => x.Student).WithMany().HasForeignKey(x => x.StudentId)
                .OnDelete(DeleteBehavior.Restrict);
            // feedback has no university_id of its own; inherit tenancy from its report.
            e.HasQueryFilter(f => f.Report.UniversityId == _tenant.UniversityId);
        });

        b.Entity<IdempotencyKey>(e =>
        {
            e.ToTable("idempotency_keys");
            e.HasKey(x => x.Id);
            e.HasIndex(x => new { x.UserId, x.Endpoint, x.Key }).IsUnique();
        });

        // Tenancy: every tenant-owned aggregate is filtered in addition to the
        // composite foreign keys that make cross-tenant references impossible.
        b.Entity<Report>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<ReportHistory>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<ReportMedia>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<Location>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<Building>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<Department>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<Category>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);
        b.Entity<FacilityQrCode>().HasQueryFilter(x => x.UniversityId == _tenant.UniversityId);

        ApplySnakeCase(b);
    }

    /// <summary>Maps CLR property names to the snake_case columns used by db/schema.sql.</summary>
    private static void ApplySnakeCase(ModelBuilder b)
    {
        foreach (var entity in b.Model.GetEntityTypes())
        {
            foreach (var property in entity.GetProperties())
            {
                var column = property.GetColumnName();
                if (column == "xmin") continue;
                property.SetColumnName(ToSnakeCase(column));
            }
        }
    }

    private static string ToSnakeCase(string name)
    {
        var builder = new System.Text.StringBuilder(name.Length + 8);
        for (var i = 0; i < name.Length; i++)
        {
            var c = name[i];
            if (char.IsUpper(c))
            {
                if (i > 0 && (char.IsLower(name[i - 1]) || (i + 1 < name.Length && char.IsLower(name[i + 1]))))
                    builder.Append('_');
                builder.Append(char.ToLowerInvariant(c));
            }
            else
            {
                builder.Append(c);
            }
        }

        return builder.ToString();
    }
}
