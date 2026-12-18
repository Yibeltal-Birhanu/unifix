using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Auth;
using UniFix.Application.Common;
using UniFix.Contracts;
using UniFix.Domain;
using UniFix.Infrastructure.Persistence;
using UniFix.Infrastructure.Security;
using Xunit;

namespace UniFix.IntegrationTests;

/// <summary>
/// The join-request queue: an admin of the account's own university decides a
/// Pending sign-up, the decision is audited, and only then can the account sign in.
/// </summary>
public sealed class UserApprovalTests
{
    private const string Password = "Passw0rd!";

    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres";

    [Fact]
    public async Task Approving_a_pending_account_lets_the_member_sign_in()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (wsuId, adminId) = await SeedAdminAsync(db, "WSU", RoleName.Admin);
        var pending = await SeedPendingMemberAsync(db, wsuId, "UGR-WSU-9201");

        var approved = await new ApproveUserHandler(
                db, new TestCurrentUser(adminId, wsuId, RoleName.Admin))
            .HandleAsync(pending.Id, CancellationToken.None);

        Assert.Equal("Approved", approved.ApprovalStatus);
        Assert.NotNull(approved.ApprovedAt);

        var stored = await db.Users.SingleAsync(u => u.Id == pending.Id);
        Assert.Equal(ApprovalStatus.Approved, stored.ApprovalStatus);
        Assert.Equal(adminId, stored.ApprovedBy);

        var session = await CreateLoginHandler(db).HandleAsync(
            new LoginRequest(null, Password, "UGR-WSU-9201"), CancellationToken.None);
        Assert.Equal(pending.Id, session.User.Id);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task Rejecting_a_pending_account_keeps_it_out_of_the_app()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (wsuId, adminId) = await SeedAdminAsync(db, "WSU", RoleName.Admin);
        var pending = await SeedPendingMemberAsync(db, wsuId, "UGR-WSU-9202");

        var rejected = await new RejectUserHandler(
                db, new TestCurrentUser(adminId, wsuId, RoleName.Admin))
            .HandleAsync(pending.Id, CancellationToken.None);

        Assert.Equal("Rejected", rejected.ApprovalStatus);

        var error = await Assert.ThrowsAsync<AppException>(() => CreateLoginHandler(db).HandleAsync(
            new LoginRequest(null, Password, "UGR-WSU-9202"), CancellationToken.None));
        Assert.Equal("account_rejected", error.Code);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task Only_a_pending_account_can_be_decided()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (wsuId, adminId) = await SeedAdminAsync(db, "WSU", RoleName.Admin);
        var pending = await SeedPendingMemberAsync(db, wsuId, "UGR-WSU-9203");
        var handler = new ApproveUserHandler(db, new TestCurrentUser(adminId, wsuId, RoleName.Admin));

        await handler.HandleAsync(pending.Id, CancellationToken.None);

        var error = await Assert.ThrowsAsync<AppException>(
            () => handler.HandleAsync(pending.Id, CancellationToken.None));
        Assert.Equal(409, error.StatusCode);
        Assert.Equal("not_pending", error.Code);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task An_admin_of_another_university_cannot_decide_the_request()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (wsuId, _) = await SeedAdminAsync(db, "WSU", RoleName.Admin);
        var (duId, duAdminId) = await SeedAdminAsync(db, "DU", RoleName.Admin);
        var pending = await SeedPendingMemberAsync(db, wsuId, "UGR-WSU-9204");

        var error = await Assert.ThrowsAsync<AppException>(() =>
            new ApproveUserHandler(db, new TestCurrentUser(duAdminId, duId, RoleName.Admin))
                .HandleAsync(pending.Id, CancellationToken.None));
        Assert.Equal(404, error.StatusCode);

        var stored = await db.Users.SingleAsync(u => u.Id == pending.Id);
        Assert.Equal(ApprovalStatus.Pending, stored.ApprovalStatus);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task A_non_manager_cannot_decide_requests()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (wsuId, _) = await SeedAdminAsync(db, "WSU", RoleName.Admin);
        var pending = await SeedPendingMemberAsync(db, wsuId, "UGR-WSU-9205");

        var error = await Assert.ThrowsAsync<AppException>(() =>
            new ApproveUserHandler(db, new TestCurrentUser(pending.Id, wsuId))
                .HandleAsync(pending.Id, CancellationToken.None));
        Assert.Equal(403, error.StatusCode);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task The_join_request_queue_lists_only_pending_accounts_of_this_university()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (wsuId, adminId) = await SeedAdminAsync(db, "WSU", RoleName.Admin);
        var (duId, _) = await SeedAdminAsync(db, "DU", RoleName.Admin);
        await SeedPendingMemberAsync(db, wsuId, "UGR-WSU-9206");
        await SeedPendingMemberAsync(db, duId, "UGR-DU-9206");

        var queue = await new ListUsersHandler(db, new TestCurrentUser(adminId, wsuId, RoleName.Admin))
            .HandleAsync("Pending", CancellationToken.None);

        Assert.Contains(queue, u => u.ApprovalStatus == "Pending" && u.University?.Code == "WSU");
        Assert.DoesNotContain(queue, u => u.University?.Code == "DU");
        Assert.All(queue, u => Assert.Equal("Pending", u.ApprovalStatus));

        var rejectedFilter = await Assert.ThrowsAsync<AppException>(() =>
            new ListUsersHandler(db, new TestCurrentUser(adminId, wsuId, RoleName.Admin))
                .HandleAsync("Maybe", CancellationToken.None));
        Assert.Equal(422, rejectedFilter.StatusCode);

        await tx.RollbackAsync();
    }

    private static LoginHandler CreateLoginHandler(UniFixDbContext db) => new(
        db,
        new BcryptPasswordHasher(),
        new JwtTokenService(new JwtOptions { Key = new string('k', 32) }),
        Microsoft.Extensions.Options.Options.Create(new IdentityOptions()));

    private static UniFixDbContext CreateDb()
    {
        var options = new DbContextOptionsBuilder<UniFixDbContext>()
            .UseNpgsql(ConnectionString)
            .Options;
        return new UniFixDbContext(options, new TestTenant(Guid.Empty));
    }

    private static async Task<(Guid UniversityId, Guid UserId)> SeedAdminAsync(
        UniFixDbContext db, string code, RoleName role)
    {
        var university = await db.Universities.FirstAsync(u => u.Code == code);
        var now = DateTime.UtcNow;
        var user = new User
        {
            Id = Guid.NewGuid(),
            UniversityId = university.Id,
            FullName = $"{code} Approval Admin",
            Email = $"approval-admin-{code}-{Guid.NewGuid():N}@example.edu",
            PasswordHash = new BcryptPasswordHasher().Hash(Password),
            CreatedAt = now,
            UpdatedAt = now,
            Roles = new List<UserRole>
            {
                new() { UserId = Guid.Empty, RoleId = AdminRules.RoleId(role), GrantedAt = now }
            }
        };
        foreach (var granted in user.Roles) granted.UserId = user.Id;

        db.Users.Add(user);
        await db.SaveChangesAsync();
        return (university.Id, user.Id);
    }

    private static async Task<User> SeedPendingMemberAsync(
        UniFixDbContext db, Guid universityId, string membershipNumber)
    {
        var now = DateTime.UtcNow;
        var user = new User
        {
            Id = Guid.NewGuid(),
            UniversityId = universityId,
            FullName = "Queue Probe",
            Email = $"queue-probe-{Guid.NewGuid():N}@wsu.edu.et",
            UniversityIdNumber = membershipNumber,
            PasswordHash = new BcryptPasswordHasher().Hash(Password),
            ApprovalStatus = ApprovalStatus.Pending,
            CreatedAt = now,
            UpdatedAt = now,
            Roles = new List<UserRole>
            {
                new() { UserId = Guid.Empty, RoleId = AdminRules.RoleId(RoleName.Student), GrantedAt = now }
            }
        };
        foreach (var granted in user.Roles) granted.UserId = user.Id;

        db.Users.Add(user);
        await db.SaveChangesAsync();
        return user;
    }

    private sealed class TestCurrentUser : ICurrentUser
    {
        private readonly Guid _userId;
        private readonly Guid _universityId;
        private readonly IReadOnlyList<RoleName> _roles;

        public TestCurrentUser(Guid userId, Guid universityId, params RoleName[] roles)
        {
            _userId = userId;
            _universityId = universityId;
            _roles = roles.Length == 0 ? [RoleName.Student] : roles;
        }

        public Guid UserId => _userId;
        public Guid? UniversityId => _universityId;
        public IReadOnlyList<RoleName> Roles => _roles;
        public bool IsInRole(RoleName role) => Roles.Contains(role);
    }

    private sealed class TestTenant : ITenantProvider
    {
        public TestTenant(Guid universityId) => UniversityId = universityId;
        public Guid UniversityId { get; }
    }
}
