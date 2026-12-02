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
    private readonly ListUniversitiesHandler _listUniversities;
    private readonly CreateUniversityHandler _createUniversity;

    public AdminController(
        ListUsersHandler listUsers,
        CreateUserHandler createUser,
        UpdateUserHandler updateUser,
        ListUniversitiesHandler listUniversities,
        CreateUniversityHandler createUniversity)
    {
        _listUsers = listUsers;
        _createUser = createUser;
        _updateUser = updateUser;
        _listUniversities = listUniversities;
        _createUniversity = createUniversity;
    }

    [HttpGet("users")]
    public Task<IReadOnlyList<UserDetailDto>> ListUsers(CancellationToken ct) =>
        _listUsers.HandleAsync(ct);

    [HttpPost("users")]
    public Task<UserDetailDto> CreateUser([FromBody] CreateUserRequest request, CancellationToken ct) =>
        _createUser.HandleAsync(request, ct);

    [HttpPatch("users/{id:guid}")]
    public Task<UserDetailDto> UpdateUser(
        Guid id, [FromBody] UpdateUserRequest request, CancellationToken ct) =>
        _updateUser.HandleAsync(id, request, ct);

    [HttpGet("universities")]
    public Task<IReadOnlyList<UniversityDto>> ListUniversities(CancellationToken ct) =>
        _listUniversities.HandleAsync(ct);

    [HttpPost("universities")]
    public async Task<IActionResult> CreateUniversity(
        [FromBody] CreateUniversityRequest request, CancellationToken ct) =>
        Created(string.Empty, await _createUniversity.HandleAsync(request, ct));
}
