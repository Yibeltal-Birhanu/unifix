using UniFix.Application.Auth;
using UniFix.Application.Common;
using UniFix.Domain;
using Xunit;

namespace UniFix.UnitTests;

public sealed class SignUpRuleTests
{
    [Theory]
    [InlineData("Student", RoleName.Student)]
    [InlineData("student", RoleName.Student)]
    [InlineData("Teacher", RoleName.Teacher)]
    [InlineData("CommunityWorker", RoleName.CommunityWorker)]
    [InlineData("communityworker", RoleName.CommunityWorker)]
    public void University_members_may_claim_their_own_role(string value, RoleName expected)
    {
        Assert.Equal(expected, SignUpRules.ParseRole(value));
    }

    [Theory]
    [InlineData("Technician")]
    [InlineData("Admin")]
    [InlineData("SuperAdmin")]
    [InlineData("Wizard")]
    [InlineData("")]
    public void Staff_roles_can_never_be_self_selected(string value)
    {
        var error = Assert.Throws<AppException>(() => SignUpRules.ParseRole(value));
        Assert.Equal(422, error.StatusCode);
        Assert.True(error.Errors!.ContainsKey("role"));
    }

    [Fact]
    public void A_missing_role_is_rejected()
    {
        Assert.Throws<AppException>(() => SignUpRules.ParseRole(null));
    }

    [Fact]
    public void Community_signup_is_closed_until_the_university_publishes_a_code()
    {
        var error = Assert.Throws<AppException>(
            () => SignUpRules.EnsureJoinCode(null, "anything"));
        Assert.Equal(403, error.StatusCode);
        Assert.Equal("sign_up_closed", error.Code);
    }

    [Fact]
    public void The_join_code_must_match_what_the_university_published()
    {
        var error = Assert.Throws<AppException>(
            () => SignUpRules.EnsureJoinCode("WSUOPEN26", "wrong-code"));
        Assert.Equal(403, error.StatusCode);
        Assert.Equal("invalid_join_code", error.Code);

        Assert.Throws<AppException>(() => SignUpRules.EnsureJoinCode("WSUOPEN26", null));
        Assert.Throws<AppException>(() => SignUpRules.EnsureJoinCode("WSUOPEN26", "   "));
    }

    [Fact]
    public void The_join_code_is_case_insensitive_and_trimmed()
    {
        SignUpRules.EnsureJoinCode("WSUOPEN26", "  wsuopen26  ");
    }

    [Fact]
    public void An_admin_entered_join_code_is_normalised()
    {
        Assert.Equal("WSUOPEN26", SignUpRules.ValidateJoinCode("  wsuopen26 "));
        Assert.Equal("ABC123", SignUpRules.ValidateJoinCode("abc123"));
    }

    [Fact]
    public void An_empty_join_code_closes_community_signup()
    {
        Assert.Null(SignUpRules.ValidateJoinCode("   "));
    }

    [Theory]
    [InlineData("SHORT")]          // too short
    [InlineData("wsu-open-2026")]  // punctuation
    [InlineData("WSU OPEN 26")]    // space
    [InlineData("UNIVERSITYCODETOOLONGFORJOINCODEEXTRA")] // too long
    public void A_malformed_join_code_is_rejected(string value)
    {
        var error = Assert.Throws<AppException>(() => SignUpRules.ValidateJoinCode(value));
        Assert.Equal(422, error.StatusCode);
        Assert.True(error.Errors!.ContainsKey("joinCode"));
    }
}
