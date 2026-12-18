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
/// Self-service sign-up: which roles a stranger may claim, what proves they belong
/// to the university, and the Pending state that keeps them out of the app until a
/// university admin approves them.
/// </summary>
public sealed class SelfRegistrationTests
{
    private const string Password = "Passw0rd!";
    private const string JoinCode = "WSUOPEN26";

    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres";

    [Fact]
    public async Task A_student_signs_up_with_a_membership_number_and_waits_for_approval()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();

        var response = await CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Probe Student", NewEmail(), Password, "UGR-WSU-9101", "WSU", "Student"),
            CancellationToken.None);

        Assert.Equal("Pending", response.ApprovalStatus);
        Assert.False(string.IsNullOrWhiteSpace(response.Message));

        // No token was issued: the account cannot sign in yet.
        var error = await Assert.ThrowsAsync<AppException>(() => CreateLoginHandler(db).HandleAsync(
            new LoginRequest(null, Password, "UGR-WSU-9101"), CancellationToken.None));
        Assert.Equal("account_pending_approval", error.Code);

        // Once an admin approves it, the same membership number signs in.
        var user = await db.Users.SingleAsync(u => u.UniversityIdNumber == "UGR-WSU-9101");
        user.ApprovalStatus = ApprovalStatus.Approved;
        await db.SaveChangesAsync();

        var session = await CreateLoginHandler(db).HandleAsync(
            new LoginRequest(null, Password, "UGR-WSU-9101"), CancellationToken.None);
        Assert.Equal(user.Id, session.User.Id);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task A_community_member_needs_the_university_join_code()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        await SetJoinCodeAsync(db, JoinCode);

        var wrongCode = await Assert.ThrowsAsync<AppException>(() => CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Probe Community", NewEmail(), Password, null, "WSU", "CommunityWorker", "NOT-THE-CODE"),
            CancellationToken.None));
        Assert.Equal("invalid_join_code", wrongCode.Code);

        var response = await CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Probe Community", NewEmail(), Password, null, "WSU", "CommunityWorker", JoinCode.ToLowerInvariant()),
            CancellationToken.None);
        Assert.Equal("Pending", response.ApprovalStatus);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task Community_signup_is_closed_when_no_join_code_is_published()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();
        await SetJoinCodeAsync(db, null);

        var error = await Assert.ThrowsAsync<AppException>(() => CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Probe Community", NewEmail(), Password, null, "WSU", "CommunityWorker", JoinCode),
            CancellationToken.None));
        Assert.Equal("sign_up_closed", error.Code);

        await tx.RollbackAsync();
    }

    [Theory]
    [InlineData("Technician")]
    [InlineData("Admin")]
    [InlineData("SuperAdmin")]
    [InlineData("NotARole")]
    public async Task Staff_accounts_can_never_be_self_registered(string role)
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();

        var error = await Assert.ThrowsAsync<AppException>(() => CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Probe Staff", NewEmail(), Password, null, "WSU", role),
            CancellationToken.None));
        Assert.Equal(422, error.StatusCode);
        Assert.Equal(0, await db.Users.CountAsync(u => u.Email == $"probe-{role}@wsu.edu.et"));

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task A_membership_number_can_only_be_used_once()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();

        await CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("First Owner", NewEmail(), Password, "UGR-WSU-9102", "WSU", "Student"),
            CancellationToken.None);

        var error = await Assert.ThrowsAsync<AppException>(() => CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Second Owner", NewEmail(), Password, "ugr-wsu-9102", "WSU", "Student"),
            CancellationToken.None));
        Assert.Equal("university_id_taken", error.Code);

        await tx.RollbackAsync();
    }

    [Fact]
    public async Task A_membership_number_must_match_the_university_it_is_registered_against()
    {
        await using var db = CreateDb();
        await using var tx = await db.Database.BeginTransactionAsync();

        var error = await Assert.ThrowsAsync<AppException>(() => CreateRegisterHandler(db).HandleAsync(
            new RegisterRequest("Wrong Tenant", NewEmail(), Password, "UGR-DU-9103", "WSU", "Student"),
            CancellationToken.None));
        Assert.Equal(422, error.StatusCode);

        await tx.RollbackAsync();
    }

    private static RegisterHandler CreateRegisterHandler(UniFixDbContext db) => new(
        db,
        new BcryptPasswordHasher(),
        Microsoft.Extensions.Options.Options.Create(new IdentityOptions()));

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

    private static async Task SetJoinCodeAsync(UniFixDbContext db, string? joinCode)
    {
        var university = await db.Universities.FirstAsync(u => u.Code == "WSU");
        university.JoinCode = joinCode;
        await db.SaveChangesAsync();
    }

    private static string NewEmail() => $"signup-probe-{Guid.NewGuid():N}@wsu.edu.et";

    private sealed class TestTenant : ITenantProvider
    {
        public TestTenant(Guid universityId) => UniversityId = universityId;
        public Guid UniversityId { get; }
    }
}
