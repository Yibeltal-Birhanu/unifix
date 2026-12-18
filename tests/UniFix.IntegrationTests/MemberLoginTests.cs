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
/// Sign-in by university membership number and the admission gate that keeps
/// self-registered accounts out of the app until a university admin approves them.
/// Runs against the seeded database (UNIFIX_TEST_CONNECTION, or localhost:55432).
/// </summary>
public sealed class MemberLoginTests
{
    private const string Password = "Passw0rd!";

    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres";

    [Fact]
    public async Task Members_can_sign_in_with_their_membership_number_or_email()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        var (universityId, _) = await SeedMemberAsync(db, ApprovalStatus.Approved, "UGR-WSU-9001");
        var handler = CreateHandler(db);

        var byId = await handler.HandleAsync(
            new LoginRequest(null, Password, "ugr-wsu-9001"), CancellationToken.None);
        Assert.Equal(universityId, byId.User.University!.Id);
        Assert.Contains("Student", byId.User.Roles);

        var byEmail = await handler.HandleAsync(
            new LoginRequest($"{byId.User.Email}", Password), CancellationToken.None);
        Assert.Equal(byId.User.Id, byEmail.User.Id);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task Pending_members_cannot_sign_in_until_an_admin_approves_them()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        await SeedMemberAsync(db, ApprovalStatus.Pending, "UGR-WSU-9002");
        var handler = CreateHandler(db);

        var error = await Assert.ThrowsAsync<AppException>(() => handler.HandleAsync(
            new LoginRequest(null, Password, "UGR-WSU-9002"), CancellationToken.None));
        Assert.Equal(403, error.StatusCode);
        Assert.Equal("account_pending_approval", error.Code);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task Rejected_members_are_told_the_request_was_declined()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        await SeedMemberAsync(db, ApprovalStatus.Rejected, "UGR-WSU-9003");
        var handler = CreateHandler(db);

        var error = await Assert.ThrowsAsync<AppException>(() => handler.HandleAsync(
            new LoginRequest(null, Password, "UGR-WSU-9003"), CancellationToken.None));
        Assert.Equal(403, error.StatusCode);
        Assert.Equal("account_rejected", error.Code);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task A_wrong_password_does_not_reveal_the_approval_status()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        await SeedMemberAsync(db, ApprovalStatus.Pending, "UGR-WSU-9004");
        var handler = CreateHandler(db);

        var error = await Assert.ThrowsAsync<AppException>(() => handler.HandleAsync(
            new LoginRequest(null, "wrong-password", "UGR-WSU-9004"), CancellationToken.None));
        Assert.Equal(401, error.StatusCode);
        Assert.Equal("invalid_credentials", error.Code);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task A_membership_number_from_another_university_does_not_resolve()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        await SeedMemberAsync(db, ApprovalStatus.Approved, "UGR-WSU-9005");
        var handler = CreateHandler(db);

        var error = await Assert.ThrowsAsync<AppException>(() => handler.HandleAsync(
            new LoginRequest(null, Password, "UGR-DU-9005"), CancellationToken.None));
        Assert.Equal(401, error.StatusCode);

        await tx.RollbackAsync();
    }

    private static LoginHandler CreateHandler(UniFixDbContext db) => new(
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

    private static async Task<(Guid UniversityId, Guid UserId)> SeedMemberAsync(
        UniFixDbContext db, ApprovalStatus status, string membershipNumber)
    {
        var university = await db.Universities.FirstAsync(u => u.Code == "WSU");
        var now = DateTime.UtcNow;
        var user = new User
        {
            Id = Guid.NewGuid(),
            UniversityId = university.Id,
            FullName = "Login Probe",
            Email = $"login-probe-{Guid.NewGuid():N}@wsu.edu.et",
            UniversityIdNumber = membershipNumber,
            PasswordHash = new BcryptPasswordHasher().Hash(Password),
            ApprovalStatus = status,
            CreatedAt = now,
            UpdatedAt = now,
            Roles = new List<UserRole>
            {
                new() { UserId = Guid.Empty, RoleId = 1, GrantedAt = now } // Student
            }
        };
        foreach (var role in user.Roles) role.UserId = user.Id;

        db.Users.Add(user);
        await db.SaveChangesAsync();
        return (university.Id, user.Id);
    }

    private sealed class TestTenant : ITenantProvider
    {
        public TestTenant(Guid universityId) => UniversityId = universityId;
        public Guid UniversityId { get; }
    }
}
