using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Reports;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1/assignments")]
[Authorize]
public sealed class AssignmentsController : ControllerBase
{
    private readonly GetMyAssignmentsHandler _my;

    public AssignmentsController(GetMyAssignmentsHandler my) => _my = my;

    /// <summary>
    /// Technician task list. status=active is the default working set; status=history
    /// is completed work. Both share the overdue-first ordering used by /reports.
    /// </summary>
    [HttpGet("my")]
    public Task<PagedResult<AssignmentListItemDto>> My(
        [FromQuery] string? status,
        [FromQuery] string? cursor,
        [FromQuery] int limit,
        CancellationToken ct) =>
        _my.HandleAsync(status, cursor, limit == 0 ? 25 : limit, ct);
}
