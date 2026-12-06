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
    private readonly GetDetailedAnalyticsHandler _detailed;
    private readonly ExportAnalyticsCsvHandler _export;

    public AnalyticsController(
        GetOverviewHandler overview,
        GetDetailedAnalyticsHandler detailed,
        ExportAnalyticsCsvHandler export)
    {
        _overview = overview;
        _detailed = detailed;
        _export = export;
    }

    [HttpGet("overview")]
    public Task<OverviewDto> Overview(CancellationToken ct) => _overview.HandleAsync(ct);

    [HttpGet("detailed")]
    public Task<DetailedAnalyticsDto> Detailed(
        [FromQuery] int days = 30,
        [FromQuery] Guid? buildingId = null,
        [FromQuery] Guid? categoryId = null,
        [FromQuery] Guid? departmentId = null,
        CancellationToken ct = default) =>
        _detailed.HandleAsync(new AnalyticsFilter(days, buildingId, categoryId, departmentId), ct);

    [HttpGet("export")]
    public async Task<IActionResult> Export(
        [FromQuery] int days = 30,
        [FromQuery] Guid? buildingId = null,
        [FromQuery] Guid? categoryId = null,
        [FromQuery] Guid? departmentId = null,
        CancellationToken ct = default)
    {
        var (bytes, fileName) = await _export.HandleAsync(
            new AnalyticsFilter(days, buildingId, categoryId, departmentId), ct);
        return File(bytes, "text/csv; charset=utf-8", fileName);
    }
}
