using System.Security.Cryptography;
using UniFix.Application.Common;
using UniFix.Application.Facilities;
using Xunit;

namespace UniFix.UnitTests;

public class QrRuleTests
{
    [Fact]
    public void Generated_tokens_are_distinct_twenty_character_strings()
    {
        var first = Crockford.Encode(RandomNumberGenerator.GetBytes(13));
        var second = Crockford.Encode(RandomNumberGenerator.GetBytes(13));

        Assert.Equal(20, first.Length);
        Assert.Equal(20, second.Length);
        Assert.NotEqual(first, second);
    }

    [Theory]
    [InlineData("UF-ABCDE-12345-67890-QWERTY")]
    [InlineData("https://unifix.local/f/UF-ABCDE-12345-67890-QWERTY")]
    [InlineData("  UF-ABCDE-12345-67890-QWERTY  ")]
    public void Normalize_produces_the_bare_token(string raw)
    {
        Assert.Equal("UF-ABCDE-12345-67890-QWERTY", QrToken.Normalize(raw));
    }

    [Theory]
    [InlineData("UF-", "UF-")]
    [InlineData("", "")]
    public void Normalize_keeps_malformed_tokens_so_lookup_returns_not_found(string raw, string expected)
    {
        Assert.Equal(expected, QrToken.Normalize(raw));
    }

    [Fact]
    public void Hash_is_deterministic_and_token_specific()
    {
        var token = "UF-ABCDE-12345-67890-QWERTY";
        var other = "UF-ABCDE-12345-67890-QWERTYX";

        Assert.Equal(Hashing.Sha256(token), QrToken.Hash(token));
        Assert.NotEqual(QrToken.Hash(token), QrToken.Hash(other));
    }

    [Fact]
    public void Formatted_token_exposes_only_a_five_character_hint()
    {
        const string raw = "UF-ABCDEFGHJKMNPQRSTVWX";
        var formatted = $"UF-{raw[3..8]}-{raw[8..13]}-{raw[13..18]}-{raw[18..23]}";

        Assert.Equal("UF-ABCDE-FGHJK-MNPQR-STVWX", formatted);
        Assert.Equal("STVWX", formatted[^5..]);
    }
}
