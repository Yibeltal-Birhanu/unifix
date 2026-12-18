using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Auth;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

/// <summary>
/// Identity administration. Admin is scoped to its own university by the handlers;
/// SuperAdmin can provision universities and manage accounts across tenants.
/// </summary>
[ApiController]
[Route("api/v1")]
[Authorize]
public sealed class AdminController : ControllerBase
{
    private readonly ListUsersHandler _listUsers;
    private readonly CreateUserHandler _createUser;
    private readonly UpdateUserHandler _updateUser;
    private readonly DeleteUserHandler _deleteUser;
    private readonly ApproveUserHandler _approveUser;
    private readonly RejectUserHandler _rejectUser;
    private readonly ListUniversitiesHandler _listUniversities;
    private readonly CreateUniversityHandler _createUniversity;
    private readonly GetUniversitySettingsHandler _getUniversitySettings;
    private readonly UpdateUniversitySettingsHandler _updateUniversitySettings;

    public AdminController(
        ListUsersHandler listUsers,
        CreateUserHandler createUser,
        UpdateUserHandler updateUser,
        DeleteUserHandler deleteUser,
        ApproveUserHandler approveUser,
        RejectUserHandler rejectUser,
        ListUniversitiesHandler listUniversities,
        CreateUniversityHandler createUniversity,
        GetUniversitySettingsHandler getUniversitySettings,
        UpdateUniversitySettingsHandler updateUniversitySettings)
    {
        _listUsers = listUsers;
        _createUser = createUser;
        _updateUser = updateUser;
        _deleteUser = deleteUser;
        _approveUser = approveUser;
        _rejectUser = rejectUser;
        _listUniversities = listUniversities;
        _createUniversity = createUniversity;
        _getUniversitySettings = getUniversitySettings;
        _updateUniversitySettings = updateUniversitySettings;
    }

    [HttpGet("users")]
    public Task<IReadOnlyList<UserDetailDto>> ListUsers(
        [FromQuery] string? approvalStatus, CancellationToken ct) =>
        _listUsers.HandleAsync(approvalStatus, ct);

    [HttpPost("users")]
    public Task<UserDetailDto> CreateUser([FromBody] CreateUserRequest request, CancellationToken ct) =>
        _createUser.HandleAsync(request, ct);

    /// <summary>Approves a self-service sign-up so the account can sign in.</summary>
    [HttpPost("users/{id:guid}/approve")]
    public Task<UserDetailDto> ApproveUser(Guid id, CancellationToken ct) =>
        _approveUser.HandleAsync(id, ct);

    /// <summary>Declines a self-service sign-up; the account can never sign in.</summary>
    [HttpPost("users/{id:guid}/reject")]
    public Task<UserDetailDto> RejectUser(Guid id, CancellationToken ct) =>
        _rejectUser.HandleAsync(id, ct);

    [HttpPatch("users/{id:guid}")]
    public Task<UserDetailDto> UpdateUser(
        Guid id, [FromBody] UpdateUserRequest request, CancellationToken ct) =>
        _updateUser.HandleAsync(id, request, ct);

    [HttpDelete("users/{id:guid}")]
    public Task<UserDetailDto> DeleteUser(Guid id, CancellationToken ct) =>
        _deleteUser.HandleAsync(id, ct);

    [HttpGet("universities")]
    public Task<IReadOnlyList<UniversityDto>> ListUniversities(CancellationToken ct) =>
        _listUniversities.HandleAsync(ct);

    [HttpPost("universities")]
    public async Task<IActionResult> CreateUniversity(
        [FromBody] CreateUniversityRequest request, CancellationToken ct) =>
        Created(string.Empty, await _createUniversity.HandleAsync(request, ct));

    [HttpGet("settings/university")]
    public Task<UniversitySettingsDto> GetUniversitySettings(CancellationToken ct) =>
        _getUniversitySettings.HandleAsync(ct);

    [HttpPatch("settings/university")]
    public Task<UniversitySettingsDto> UpdateUniversitySettings(
        [FromBody] UpdateUniversitySettingsRequest request, CancellationToken ct) =>
        _updateUniversitySettings.HandleAsync(request, ct);
}
