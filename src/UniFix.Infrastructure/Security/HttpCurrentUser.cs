using System.Security.Claims;
using Microsoft.AspNetCore.Http;
using UniFix.Application.Abstractions;
using UniFix.Domain;

namespace UniFix.Infrastructure.Security;

/// <summary>Reads the authenticated principal from the current HTTP request.</summary>
public sealed class HttpCurrentUser : ICurrentUser
{
    private readonly IHttpContextAccessor _accessor;

    public HttpCurrentUser(IHttpContextAccessor accessor) => _accessor = accessor;

    private ClaimsPrincipal? Principal => _accessor.HttpContext?.User;

    public Guid UserId
    {
        get
        {
            var raw = Principal?.FindFirstValue("sub");
            return Guid.TryParse(raw, out var id) ? id : Guid.Empty;
        }
    }

    public Guid? UniversityId
    {
        get
        {
            var raw = Principal?.FindFirstValue("uni");
            return Guid.TryParse(raw, out var id) ? id : null;
        }
    }

    public IReadOnlyList<RoleName> Roles =>
        Principal?.FindAll("role")
            .Select(c => Enum.TryParse<RoleName>(c.Value, out var r) ? r : (RoleName?)null)
            .Where(r => r is not null)
            .Select(r => r!.Value)
            .ToList()
        ?? new List<RoleName>();

    public bool IsInRole(RoleName role) => Roles.Contains(role);
}
