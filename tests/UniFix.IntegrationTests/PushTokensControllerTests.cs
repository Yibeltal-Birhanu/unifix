using Microsoft.EntityFrameworkCore;
using UniFix.Api.Controllers;
using UniFix.Application.Abstractions;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;
using UniFix.Infrastructure.Persistence;
using Xunit;

namespace UniFix.IntegrationTests;

public sealed class PushTokensControllerTests
{
    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres";

    [Fact]
    public async Task Register_is_tenant_scoped_upsert_and_remove_requires_matching_user()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var otherUserId = await db.Users
            .IgnoreQueryFilters()
            .Where(u => u.UniversityId == universityId && u.Id != userId)
            .Select(u => u.Id)
            .FirstAsync();
        var token = "test-device-" + Guid.NewGuid().ToString("N");
        var current = new TestCurrentUser(userId, universityId);
        var other = new TestCurrentUser(otherUserId, universityId);
        var controller = new PushTokensController(db, current);

        try
        {
            await controller.Register(
                new PushTokenRequest(token, "Android"),
                CancellationToken.None);

            var registered = await db.DeviceTokens.AsNoTracking().SingleAsync(d => d.Token == token);
            Assert.Equal(universityId, registered.UniversityId);
            Assert.Equal(userId, registered.UserId);
            Assert.Equal("android", registered.Platform);
            Assert.Null(registered.RevokedAt);

            await controller.Register(
                new PushTokenRequest(token, "ios"),
                CancellationToken.None);

            Assert.Equal(1, await db.DeviceTokens.CountAsync(d => d.Token == token));
            var updated = await db.DeviceTokens.AsNoTracking().SingleAsync(d => d.Token == token);
            Assert.Equal("ios", updated.Platform);
            Assert.True(updated.LastSeenAt >= registered.LastSeenAt);

            var otherController = new PushTokensController(db, other);
            await otherController.Remove(new PushTokenRequest(token), CancellationToken.None);
            Assert.True(await db.DeviceTokens.AnyAsync(d => d.Token == token));

            await controller.Remove(new PushTokenRequest(token), CancellationToken.None);
            Assert.False(await db.DeviceTokens.AnyAsync(d => d.Token == token));
        }
        finally
        {
            await db.DeviceTokens.Where(d => d.Token == token).ExecuteDeleteAsync();
        }
    }

    [Fact]
    public async Task Invalid_token_or_platform_is_rejected()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var controller = new PushTokensController(db, new TestCurrentUser(userId, universityId));

        await Assert.ThrowsAsync<AppException>(() => controller.Register(
            new PushTokenRequest(" "),
            CancellationToken.None));
        await Assert.ThrowsAsync<AppException>(() => controller.Register(
            new PushTokenRequest("some-token", "windows"),
            CancellationToken.None));
    }

    private static UniFixDbContext CreateDb()
    {
        var options = new DbContextOptionsBuilder<UniFixDbContext>()
            .UseNpgsql(ConnectionString)
            .Options;
        return new UniFixDbContext(options, new TestTenant(Guid.Empty));
    }

    private static async Task<(Guid UniversityId, Guid UserId)> SeedRecipientAsync(UniFixDbContext db)
    {
        var universityId = await db.Universities.IgnoreQueryFilters().Select(u => u.Id).FirstAsync();
        var userId = await db.Users
            .IgnoreQueryFilters()
            .Where(u => u.UniversityId == universityId)
            .Select(u => u.Id)
            .FirstAsync();
        return (universityId, userId);
    }

    private sealed class TestCurrentUser : ICurrentUser
    {
        private readonly Guid _userId;
        private readonly Guid _universityId;

        public TestCurrentUser(Guid userId, Guid universityId)
        {
            _userId = userId;
            _universityId = universityId;
        }

        public Guid UserId => _userId;
        public Guid? UniversityId => _universityId;
        public IReadOnlyList<RoleName> Roles => [RoleName.Student];
        public bool IsInRole(RoleName role) => Roles.Contains(role);
    }

    private sealed class TestTenant : ITenantProvider
    {
        public TestTenant(Guid universityId) => UniversityId = universityId;
        public Guid UniversityId { get; }
    }
}
