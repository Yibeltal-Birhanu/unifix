using Microsoft.AspNetCore.Http;
using UniFix.Application.Abstractions;

namespace UniFix.Infrastructure.Persistence;

/// <summary>
/// Supplies the tenant id used by the global query filters. Anonymous requests (the QR
/// resolution endpoint) resolve to <see cref="Guid.Empty"/>, which matches no row; those
/// handlers explicitly bypass the filter with IgnoreQueryFilters.
/// </summary>
public sealed class HttpTenantProvider : ITenantProvider
{
    private readonly IHttpContextAccessor _accessor;

    public HttpTenantProvider(IHttpContextAccessor accessor) => _accessor = accessor;

    public Guid UniversityId
    {
        get
        {
            var raw = _accessor.HttpContext?.User.FindFirst("uni")?.Value;
            return Guid.TryParse(raw, out var id) ? id : Guid.Empty;
        }
    }
}
