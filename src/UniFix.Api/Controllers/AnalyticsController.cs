using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Analytics;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1/analytics")]
[Authorize]
public sealed class AnalyticsController : ControllerBase
{
    private readonly GetOverviewHandler _overview;

    public AnalyticsController(GetOverviewHandler overview) => _overview = overview;

    [HttpGet("overview")]
    public Task<OverviewDto> Overview(CancellationToken ct) => _overview.HandleAsync(ct);
}
