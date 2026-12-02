using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Domain;
using UniFix.Infrastructure.Persistence;

namespace UniFix.IntegrationTests;

/// <summary>
/// Guards the Week 5 foundation: WorkUpdate must map to the existing work_updates
/// table with the correct enum columns and tenant isolation. No database connection
/// is needed to inspect the EF model.
/// </summary>
public sealed class WorkUpdateMappingTests
{
    private static readonly Guid WsuId = Guid.Parse("00000000-0000-0000-0000-000000000001");

    [Fact]
    public void Work_update_maps_to_the_existing_table()
    {
        using var db = CreateContext();

        var entity = db.Model.FindEntityType(typeof(WorkUpdate));
        Assert.NotNull(entity);
        Assert.Equal("work_updates", entity.GetTableName());
        Assert.NotEmpty(entity.GetDeclaredQueryFilters());

        Assert.Equal("work_update_type", entity.FindProperty(nameof(WorkUpdate.Type))!.GetColumnType());
        Assert.Equal("report_status", entity.FindProperty(nameof(WorkUpdate.StatusFrom))!.GetColumnType());
        Assert.Equal("report_status", entity.FindProperty(nameof(WorkUpdate.StatusTo))!.GetColumnType());
        Assert.Equal("minutes_spent", entity.FindProperty(nameof(WorkUpdate.MinutesSpent))!.GetColumnName());
        Assert.Equal("author_id", entity.FindProperty(nameof(WorkUpdate.AuthorId))!.GetColumnName());
    }

    [Fact]
    public void Completion_media_can_reference_a_work_update()
    {
        using var db = CreateContext();

        var media = db.Model.FindEntityType(typeof(ReportMedia));
        Assert.NotNull(media);
        Assert.Equal("work_update_id", media.FindProperty(nameof(ReportMedia.WorkUpdateId))!.GetColumnName());
        Assert.NotNull(media.FindNavigation(nameof(ReportMedia.WorkUpdate)));
    }

    private static UniFixDbContext CreateContext()
    {
        var options = new DbContextOptionsBuilder<UniFixDbContext>()
            .UseNpgsql("Host=localhost;Database=unifix")
            .Options;
        return new UniFixDbContext(options, new FixedTenant(WsuId));
    }

    private sealed class FixedTenant : ITenantProvider
    {
        public FixedTenant(Guid universityId) => UniversityId = universityId;

        public Guid UniversityId { get; }
    }
}
