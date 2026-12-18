using System.Text.RegularExpressions;
using UniFix.Application.Common;
using UniFix.Domain;

namespace UniFix.Application.Auth;

/// <summary>
/// Rules for creating an account without an admin: which roles a person may
/// claim, and what they must present to prove they belong to the university.
///
/// Students and teachers prove membership with a university-issued number
/// (see <see cref="MemberIdRules"/>). Community members have no number, so they
/// must present the university's join code, and every self-registered account
/// is created Pending: a university admin decides whether it is real.
/// </summary>
public static class SignUpRules
{
    /// <summary>Roles a person may claim about themselves. Technicians, admins and
    /// super admins are provisioned by staff and can never be self-selected.</summary>
    public static RoleName ParseRole(string? value)
    {
        if (!Enum.TryParse<RoleName>(value, ignoreCase: true, out var role)
            || role is RoleName.Technician or RoleName.Admin or RoleName.SuperAdmin)
        {
            throw AppException.Validation("role",
                "Choose Student, Teacher or Community member. Other accounts are created by the maintenance office.");
        }
        return role;
    }

    /// <summary>Community sign-up is only open while the university publishes a join
    /// code; without one the endpoint refuses the request outright.</summary>
    public static void EnsureJoinCode(string? universityJoinCode, string? provided)
    {
        if (string.IsNullOrWhiteSpace(universityJoinCode))
            throw new AppException(403, "sign_up_closed",
                "Community sign-up is not open at this university. Ask the maintenance office for an account.");

        var normalized = (provided ?? string.Empty).Trim().ToUpperInvariant();
        if (!string.Equals(normalized, universityJoinCode, StringComparison.Ordinal))
            throw new AppException(403, "invalid_join_code",
                "That join code is not correct. Get the current code from the maintenance office.");
    }

    /// <summary>The message a fresh sign-up sees. It never reveals whether the
    /// account exists beyond what the submitter already knows.</summary>
    public static string PendingMessage(RoleName role) => role switch
    {
        RoleName.CommunityWorker =>
            "Your request has been sent to the university maintenance office. You can sign in once it is approved.",
        _ =>
            "Your request has been sent to the university maintenance office. Bring your university ID if they ask for it."
    };

    /// <summary>Normalises an admin-entered join code. Empty closes community
    /// sign-up; anything else must match the published format (the same shape the
    /// database CHECK constraint enforces).</summary>
    public static string? ValidateJoinCode(string raw)
    {
        var normalized = raw.Trim().ToUpperInvariant();
        if (normalized.Length == 0) return null;
        if (!Regex.IsMatch(normalized, "^[A-Z0-9]{6,32}$"))
            throw AppException.Validation("joinCode",
                "A join code is 6-32 letters and digits, for example WSUOPEN26.");
        return normalized;
    }
}
