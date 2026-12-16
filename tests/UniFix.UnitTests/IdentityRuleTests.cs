using UniFix.Application.Abstractions;
using UniFix.Application.Auth;
using UniFix.Application.Common;
using UniFix.Domain;
using Xunit;

namespace UniFix.UnitTests;

public class IdentityRuleTests
{
    [Theory]
    [InlineData("Passw0rd!", 0)]
    [InlineData("short", 1)]          // too short; character classes are not checked
    [InlineData("ALLUPPERCASE1", 1)]  // no lowercase
    [InlineData("alllowercase1", 1)]  // no uppercase
    [InlineData("NoDigitsHere!", 1)]  // no digit
    public void Password_policy_is_enforced(string password, int expectedErrorCount)
    {
        Assert.Equal(expectedErrorCount, PasswordRules.Validate(password).Count);
    }

    [Fact]
    public void Seeded_demo_password_satisfies_the_policy()
    {
        Assert.Empty(PasswordRules.Validate("Passw0rd!"));
    }

    [Fact]
    public void Lockout_detects_only_active_future_lockouts()
    {
        var now = new DateTime(2026, 11, 28, 12, 0, 0, DateTimeKind.Utc);
        Assert.False(LockoutRules.IsLocked(new User(), now));
        Assert.False(LockoutRules.IsLocked(new User { LockedUntil = now.AddMinutes(-1) }, now));
        Assert.True(LockoutRules.IsLocked(new User { LockedUntil = now.AddMinutes(1) }, now));
    }

    [Theory]
    [InlineData(4, 5, false)]
    [InlineData(5, 5, true)]
    [InlineData(6, 5, true)]
    [InlineData(3, 0, false)]
    public void Lockout_triggers_at_the_configured_threshold(
        int failures, int threshold, bool expected)
    {
        Assert.Equal(expected, LockoutRules.ShouldLock(failures, threshold));
    }

    [Fact]
    public void Lockout_window_never_shrinks_below_one_minute()
    {
        var now = new DateTime(2026, 11, 28, 12, 0, 0, DateTimeKind.Utc);
        Assert.Equal(now.AddMinutes(1), LockoutRules.LockUntil(now, 0));
        Assert.Equal(now.AddMinutes(15), LockoutRules.LockUntil(now, 15));
    }

    [Fact]
    public void SuperAdmin_cannot_be_granted_through_account_management()
    {
        var error = Assert.Throws<AppException>(() =>
            AdminRules.ParseRoles(new[] { "SuperAdmin" }));
        Assert.Equal(422, error.StatusCode);
    }

    [Fact]
    public void Unknown_roles_are_rejected()
    {
        Assert.Throws<AppException>(() => AdminRules.ParseRoles(new[] { "Wizard" }));
    }

    [Fact]
    public void University_member_roles_are_grantable()
    {
        var roles = AdminRules.ParseRoles(new[] { "Teacher", "CommunityWorker" });
        Assert.Equal(new[] { RoleName.Teacher, RoleName.CommunityWorker }, roles);
    }

    [Fact]
    public void Role_ids_match_the_seeded_role_table()
    {
        Assert.Equal(1, AdminRules.RoleId(RoleName.Student));
        Assert.Equal(2, AdminRules.RoleId(RoleName.Technician));
        Assert.Equal(3, AdminRules.RoleId(RoleName.Admin));
        Assert.Equal(4, AdminRules.RoleId(RoleName.SuperAdmin));
        Assert.Equal(5, AdminRules.RoleId(RoleName.Teacher));
        Assert.Equal(6, AdminRules.RoleId(RoleName.CommunityWorker));
    }

    [Fact]
    public void Non_managers_cannot_use_account_management()
    {
        Assert.Throws<AppException>(() => AdminRules.EnsureManager(FakeUser.Student()));
        Assert.Throws<AppException>(() => AdminRules.EnsureManager(FakeUser.Technician()));
    }

    [Fact]
    public void Admins_and_super_admins_can_use_account_management()
    {
        AdminRules.EnsureManager(FakeUser.Admin());
        AdminRules.EnsureManager(FakeUser.SuperAdmin());
    }

    private static class FakeUser
    {
        public static ICurrentUser Student() => new Fake(RoleName.Student);
        public static ICurrentUser Technician() => new Fake(RoleName.Technician);
        public static ICurrentUser Admin() => new Fake(RoleName.Admin);
        public static ICurrentUser SuperAdmin() => new Fake(RoleName.SuperAdmin);

        private sealed record Fake(RoleName Role) : ICurrentUser
        {
            public Guid UserId => Guid.Empty;
            public Guid? UniversityId => Role == RoleName.SuperAdmin ? null : Guid.NewGuid();
            public IReadOnlyList<RoleName> Roles => new[] { Role };
            public bool IsInRole(RoleName role) => Role == role;
        }
    }
}
