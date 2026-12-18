using System.Text.RegularExpressions;
using UniFix.Application.Common;
using UniFix.Domain;

namespace UniFix.Application.Auth;

/// <summary>A parsed university membership number.</summary>
public sealed record MemberId(string Number, string Prefix, string UniversityCode, string Serial);

/// <summary>
/// University membership numbers are how members sign in: UGR-&lt;code&gt;-&lt;serial&gt;
/// for students and TEA-&lt;code&gt;-&lt;serial&gt; for teachers. The prefix states which
/// kind of member you claim to be, and the embedded university code scopes the
/// lookup so the same serial at two universities can never collide.
///
/// Community workers, technicians and admins have no membership number and sign
/// in with their email address instead. Format and prefix-to-role binding live
/// here (not in a CHECK constraint) because roles live in another table.
/// </summary>
public static partial class MemberIdRules
{
    [GeneratedRegex(@"^[A-Z]{3}-[A-Z]{2,8}-[0-9]{3,10}$")]
    private static partial Regex Pattern();

    private static readonly IReadOnlyDictionary<RoleName, string> Prefixes =
        new Dictionary<RoleName, string>
        {
            [RoleName.Student] = "UGR",
            [RoleName.Teacher] = "TEA"
        };

    /// <summary>The prefix a role's membership number must carry, or null when the
    /// role has no membership number.</summary>
    public static string? PrefixFor(RoleName role) =>
        Prefixes.TryGetValue(role, out var prefix) ? prefix : null;

    /// <summary>True when a role signs in with a membership number rather than an email.</summary>
    public static bool UsesMembershipNumber(RoleName role) => PrefixFor(role) is not null;

    public static string Normalize(string? raw) =>
        (raw ?? string.Empty).Trim().ToUpperInvariant();

    public static bool TryParse(string? raw, out MemberId id)
    {
        id = null!;
        var value = Normalize(raw);
        if (!Pattern().IsMatch(value)) return false;

        var parts = value.Split('-');
        if (!Prefixes.Values.Contains(parts[0])) return false; // only UGR- and TEA- are issued

        id = new MemberId(value, parts[0], parts[1], parts[2]);
        return true;
    }

    /// <summary>True when the sign-in identifier should be read as a membership
    /// number rather than an email address.</summary>
    public static bool LooksLikeId(string? identifier) =>
        !string.IsNullOrWhiteSpace(identifier) && !identifier.Contains('@');

    /// <summary>
    /// Validates a membership number against the role it is granted and the
    /// university the account belongs to. Returns the normalized value, or null
    /// when the role has no membership number (the value must then be empty).
    /// </summary>
    public static string? EnsureForRole(string? raw, RoleName role, string universityCode)
    {
        var expected = PrefixFor(role);
        if (expected is null)
        {
            if (!string.IsNullOrWhiteSpace(raw))
                throw AppException.Validation("universityIdNumber",
                    "Only students and teachers have a university ID.");
            return null;
        }

        var example = $"{expected}-{universityCode}-0001";
        if (string.IsNullOrWhiteSpace(raw))
            throw AppException.Validation("universityIdNumber", $"Enter your university ID, for example {example}.");

        if (!TryParse(raw, out var id))
            throw AppException.Validation("universityIdNumber",
                $"University IDs look like {example}: a three-letter prefix, your university code and a number.");

        if (!string.Equals(id.Prefix, expected, StringComparison.Ordinal))
            throw AppException.Validation("universityIdNumber",
                expected == "UGR"
                    ? "Students sign in with a UGR-… university ID."
                    : "Teachers sign in with a TEA-… university ID.");

        if (!string.Equals(id.UniversityCode, universityCode, StringComparison.OrdinalIgnoreCase))
            throw AppException.Validation("universityIdNumber",
                $"Your university ID must contain your university code ({universityCode}).");

        return id.Number;
    }
}
