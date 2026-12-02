using UniFix.Domain;

namespace UniFix.Application.Common;

/// <summary>Password policy shared by registration, reset and admin-created accounts.</summary>
public static class PasswordRules
{
    // Matches the seeded demo password (Passw0rd!) so existing accounts can change it.
    public const int MinimumLength = 9;

    public static IReadOnlyList<string> Validate(string? password)
    {
        var errors = new List<string>();
        if (string.IsNullOrWhiteSpace(password) || password.Length < MinimumLength)
            errors.Add($"Password must be at least {MinimumLength} characters long.");
        else
        {
            if (!password.Any(char.IsUpper)) errors.Add("Password must contain an uppercase letter.");
            if (!password.Any(char.IsLower)) errors.Add("Password must contain a lowercase letter.");
            if (!password.Any(char.IsDigit)) errors.Add("Password must contain a digit.");
        }
        return errors;
    }

    public static void EnsureValid(string? password, string field = "newPassword")
    {
        var errors = Validate(password);
        if (errors.Count > 0)
            throw new AppException(422, "validation_failed", errors[0],
                new Dictionary<string, string[]> { [field] = errors.ToArray() });
    }
}

/// <summary>Failed-login lockout rules, kept pure so they can be unit tested.</summary>
public static class LockoutRules
{
    public static bool IsLocked(User user, DateTime now) =>
        user.LockedUntil is { } until && until > now;

    public static bool ShouldLock(int failedLoginCount, int maxFailedLogins) =>
        maxFailedLogins > 0 && failedLoginCount >= maxFailedLogins;

    public static DateTime LockUntil(DateTime now, int lockoutMinutes) =>
        now.AddMinutes(Math.Max(1, lockoutMinutes));
}
