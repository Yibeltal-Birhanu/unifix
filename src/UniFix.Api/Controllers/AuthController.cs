using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Auth;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1")]
public sealed class AuthController : ControllerBase
{
    private readonly LoginHandler _login;
    private readonly RefreshHandler _refresh;
    private readonly LogoutHandler _logout;
    private readonly GetMeHandler _me;
    private readonly RegisterHandler _register;
    private readonly ForgotPasswordHandler _forgotPassword;
    private readonly ResetPasswordHandler _resetPassword;
    private readonly ChangePasswordHandler _changePassword;

    public AuthController(
        LoginHandler login,
        RefreshHandler refresh,
        LogoutHandler logout,
        GetMeHandler me,
        RegisterHandler register,
        ForgotPasswordHandler forgotPassword,
        ResetPasswordHandler resetPassword,
        ChangePasswordHandler changePassword)
    {
        _login = login;
        _refresh = refresh;
        _logout = logout;
        _me = me;
        _register = register;
        _forgotPassword = forgotPassword;
        _resetPassword = resetPassword;
        _changePassword = changePassword;
    }

    [HttpPost("auth/login")]
    [AllowAnonymous]
    public Task<AuthResponse> Login([FromBody] LoginRequest request, CancellationToken ct) =>
        _login.HandleAsync(request, ct);

    [HttpPost("auth/refresh")]
    [AllowAnonymous]
    public Task<AuthResponse> Refresh([FromBody] RefreshRequest request, CancellationToken ct) =>
        _refresh.HandleAsync(request, ct);

    [HttpPost("auth/logout")]
    [AllowAnonymous]
    public async Task<IActionResult> Logout([FromBody] LogoutRequest? request, CancellationToken ct)
    {
        await _logout.HandleAsync(request ?? new LogoutRequest(null), ct);
        return NoContent();
    }

    /// <summary>Creates a self-service account. It answers 202: the account is
    /// Pending and receives no tokens until a university admin approves it.</summary>
    [HttpPost("auth/register")]
    [AllowAnonymous]
    public async Task<ActionResult<RegisterResponse>> Register(
        [FromBody] RegisterRequest request, CancellationToken ct)
    {
        var result = await _register.HandleAsync(request, ct);
        return StatusCode(StatusCodes.Status202Accepted, result);
    }

    [HttpPost("auth/forgot-password")]
    [AllowAnonymous]
    public Task<ForgotPasswordResponse> ForgotPassword(
        [FromBody] ForgotPasswordRequest request, CancellationToken ct) =>
        _forgotPassword.HandleAsync(request, ct);

    [HttpPost("auth/reset-password")]
    [AllowAnonymous]
    public async Task<IActionResult> ResetPassword(
        [FromBody] ResetPasswordRequest request, CancellationToken ct)
    {
        await _resetPassword.HandleAsync(request, ct);
        return NoContent();
    }

    [HttpGet("me")]
    [Authorize]
    public Task<UserDto> Me(CancellationToken ct) => _me.HandleAsync(ct);

    [HttpPost("me/password")]
    [Authorize]
    public async Task<IActionResult> ChangePassword(
        [FromBody] ChangePasswordRequest request, CancellationToken ct)
    {
        await _changePassword.HandleAsync(request, ct);
        return NoContent();
    }
}
