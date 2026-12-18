using UniFix.Application.Auth;
using UniFix.Application.Common;
using UniFix.Domain;
using Xunit;

namespace UniFix.UnitTests;

public sealed class MemberIdRuleTests
{
    [Theory]
    [InlineData("UGR-WSU-0001", "UGR", "WSU", "0001")]
    [InlineData("TEA-DU-10245", "TEA", "DU", "10245")]
    public void Valid_membership_numbers_parse(string raw, string prefix, string code, string serial)
    {
        Assert.True(MemberIdRules.TryParse(raw, out var id));
        Assert.Equal(raw, id.Number);
        Assert.Equal(prefix, id.Prefix);
        Assert.Equal(code, id.UniversityCode);
        Assert.Equal(serial, id.Serial);
    }

    [Theory]
    [InlineData("ugr-wsu-0001")]
    [InlineData("  UGR-WSU-0001  ")]
    public void Membership_numbers_are_normalized_before_parsing(string raw)
    {
        Assert.True(MemberIdRules.TryParse(raw, out var id));
        Assert.Equal("UGR-WSU-0001", id.Number);
    }

    [Theory]
    [InlineData("")]
    [InlineData("UGR-0001")]                 // university code missing
    [InlineData("UGR-WSU-12")]               // serial too short
    [InlineData("UGR-WSU-0001-EXTRA")]       // too many parts
    [InlineData("XYZ-WSU-0001")]             // unknown prefix: only UGR- and TEA- are issued
    [InlineData("hana.student@wsu.edu.et")]  // an email is not an ID
    [InlineData("WSU/1234/15")]              // legacy shape
    public void Malformed_values_do_not_parse(string raw)
    {
        Assert.False(MemberIdRules.TryParse(raw, out _));
    }

    [Fact]
    public void Prefix_is_bound_to_the_role()
    {
        Assert.Equal("UGR", MemberIdRules.PrefixFor(RoleName.Student));
        Assert.Equal("TEA", MemberIdRules.PrefixFor(RoleName.Teacher));
        Assert.Null(MemberIdRules.PrefixFor(RoleName.CommunityWorker));
        Assert.Null(MemberIdRules.PrefixFor(RoleName.Technician));
        Assert.Null(MemberIdRules.PrefixFor(RoleName.Admin));
    }

    [Fact]
    public void EnsureForRole_returns_the_normalized_membership_number()
    {
        Assert.Equal(
            "UGR-WSU-0001",
            MemberIdRules.EnsureForRole(" ugr-wsu-0001 ", RoleName.Student, "WSU"));
    }

    [Fact]
    public void EnsureForRole_rejects_the_wrong_prefix_for_the_role()
    {
        var error = Assert.Throws<AppException>(
            () => MemberIdRules.EnsureForRole("TEA-WSU-0001", RoleName.Student, "WSU"));
        Assert.Equal(422, error.StatusCode);
        Assert.True(error.Errors!.ContainsKey("universityIdNumber"));
    }

    [Fact]
    public void EnsureForRole_rejects_another_university_code()
    {
        var error = Assert.Throws<AppException>(
            () => MemberIdRules.EnsureForRole("UGR-DU-0001", RoleName.Student, "WSU"));
        Assert.Equal(422, error.StatusCode);
    }

    [Fact]
    public void EnsureForRole_requires_a_membership_number_for_students_and_teachers()
    {
        Assert.Throws<AppException>(
            () => MemberIdRules.EnsureForRole(null, RoleName.Student, "WSU"));
        Assert.Throws<AppException>(
            () => MemberIdRules.EnsureForRole("  ", RoleName.Teacher, "WSU"));
    }

    [Fact]
    public void Roles_without_a_membership_number_reject_a_value()
    {
        Assert.Null(MemberIdRules.EnsureForRole(null, RoleName.CommunityWorker, "WSU"));
        Assert.Throws<AppException>(
            () => MemberIdRules.EnsureForRole("UGR-WSU-0001", RoleName.CommunityWorker, "WSU"));
    }

    [Theory]
    [InlineData("UGR-WSU-0001", true)]
    [InlineData("hana.student@wsu.edu.et", false)]
    [InlineData("admin@wsu.edu.et", false)]
    public void LooksLikeId_only_skips_identifiers_that_carry_an_at_sign(string value, bool expected)
    {
        Assert.Equal(expected, MemberIdRules.LooksLikeId(value));
    }
}
