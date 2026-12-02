namespace UniFix.Application.Auth;

/// <summary>Tunable identity policy, bound from the Identity configuration section.</summary>
public sealed class IdentityOptions
{
    public int MaxFailedLogins { get; init; } = 5;
    public int LockoutMinutes { get; init; } = 15;
    public int ResetTokenMinutes { get; init; } = 60;
    public bool AllowSelfRegistration { get; init; } = true;

    /// <summary>
    /// Development-only convenience so a reset token can be used without SMTP.
    /// Never enable this in production; it returns a credential in the response.
    /// </summary>
    public bool ReturnResetTokenInResponse { get; init; }
}
