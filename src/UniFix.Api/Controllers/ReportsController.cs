using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Reports;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1/reports")]
[Authorize]
public sealed class ReportsController : ControllerBase
{
    private readonly SubmitReportHandler _submit;
    private readonly GetReportsHandler _list;
    private readonly GetVerificationQueueHandler _verificationQueue;
    private readonly GetReportHandler _get;
    private readonly UploadReportImageHandler _upload;
    private readonly AssignReportHandler _assign;
    private readonly CreateWorkUpdateHandler _createWorkUpdate;
    private readonly LogWorkTimeHandler _logWorkTime;
    private readonly GetWorkUpdatesHandler _getWorkUpdates;
    private readonly ChangeReportStatusHandler _status;
    private readonly VerificationDecisionHandler _verification;
    private readonly SetReportPriorityHandler _priority;
    private readonly WithdrawReportHandler _withdraw;
    private readonly SubmitFeedbackHandler _feedback;
    private readonly GetDuplicateHintHandler _duplicate;
    private readonly MarkDuplicateReportHandler _markDuplicate;

    public ReportsController(
        SubmitReportHandler submit,
        GetReportsHandler list,
        GetVerificationQueueHandler verificationQueue,
        GetReportHandler get,
        UploadReportImageHandler upload,
        AssignReportHandler assign,
        CreateWorkUpdateHandler createWorkUpdate,
        LogWorkTimeHandler logWorkTime,
        GetWorkUpdatesHandler getWorkUpdates,
        ChangeReportStatusHandler status,
        VerificationDecisionHandler verification,
        SetReportPriorityHandler priority,
        WithdrawReportHandler withdraw,
        SubmitFeedbackHandler feedback,
        GetDuplicateHintHandler duplicate,
        MarkDuplicateReportHandler markDuplicate)
    {
        _submit = submit;
        _list = list;
        _verificationQueue = verificationQueue;
        _get = get;
        _upload = upload;
        _assign = assign;
        _createWorkUpdate = createWorkUpdate;
        _logWorkTime = logWorkTime;
        _getWorkUpdates = getWorkUpdates;
        _status = status;
        _verification = verification;
        _priority = priority;
        _withdraw = withdraw;
        _feedback = feedback;
        _duplicate = duplicate;
        _markDuplicate = markDuplicate;
    }

    [HttpGet]
    public Task<PagedResult<ReportListItemDto>> List(
        [FromQuery] string? status,
        [FromQuery] Guid? buildingId,
        [FromQuery] Guid? categoryId,
        [FromQuery] Guid? locationId,
        [FromQuery] string? q,
        [FromQuery] bool overdueOnly,
        [FromQuery] string? cursor,
        [FromQuery] int limit,
        [FromQuery] string? priority,
        [FromQuery] Guid? assigneeId,
        [FromQuery] DateTime? from,
        [FromQuery] DateTime? to,
        CancellationToken ct)
    {
        var query = new ReportListQuery(status, buildingId, categoryId, locationId, q, overdueOnly, cursor,
            limit == 0 ? 25 : limit, priority, assigneeId, from, to);
        return _list.HandleAsync(query, ct);
    }

    /// <summary>Admin-only queue of completed work awaiting verification.</summary>
    [HttpGet("verification")]
    public Task<PagedResult<ReportListItemDto>> VerificationQueue(
        [FromQuery] Guid? buildingId,
        [FromQuery] Guid? categoryId,
        [FromQuery] Guid? locationId,
        [FromQuery] string? priority,
        [FromQuery] string? q,
        [FromQuery] string? cursor,
        [FromQuery] int limit,
        CancellationToken ct) =>
        _verificationQueue.HandleAsync(buildingId, categoryId, locationId, priority, q, cursor, limit, ct);

    /// <summary>Non-blocking warning before the student submits a duplicate.</summary>
    [HttpGet("duplicate-hint")]
    public Task<DuplicateHintDto> DuplicateHint(
        [FromQuery] Guid locationId, [FromQuery] Guid categoryId, CancellationToken ct) =>
        _duplicate.HandleAsync(locationId, categoryId, ct);

    /// <summary>Admin-only: close a report as duplicate and link it to the primary report.</summary>
    [HttpPost("{id:guid}/mark-duplicate")]
    public Task<ReportDetailDto> MarkDuplicate(
        Guid id,
        [FromBody] MarkDuplicateRequest request,
        CancellationToken ct) => _markDuplicate.HandleAsync(id, request, ct);

    [HttpGet("{id:guid}")]
    public Task<ReportDetailDto> Get(Guid id, CancellationToken ct) => _get.HandleAsync(id, ct);

    [HttpPost]
    public async Task<ActionResult<ReportDetailDto>> Submit(
        [FromBody] SubmitReportRequest request,
        [FromHeader(Name = "Idempotency-Key")] string? idempotencyKey,
        CancellationToken ct)
    {
        var report = await _submit.HandleAsync(request, idempotencyKey, ct);
        return CreatedAtAction(nameof(Get), new { id = report.Id }, report);
    }

    [HttpPost("{id:guid}/images")]
    [RequestSizeLimit(12 * 1024 * 1024)]
    public async Task<ActionResult<MediaDto>> Upload(
        Guid id,
        [FromForm] IFormFile file,
        [FromForm] string? kind,
        CancellationToken ct)
    {
        if (file is null || file.Length == 0)
            throw new UniFix.Application.Common.AppException(400, "file_required", "A file is required.");

        await using var stream = file.OpenReadStream();
        var media = await _upload.HandleAsync(id, stream, kind, ct);
        return Created($"/api/v1/media/{media.Id}", media);
    }

    [HttpPost("{id:guid}/assign")]
    public Task<ReportDetailDto> Assign(
        Guid id,
        [FromBody] AssignReportRequest request,
        CancellationToken ct) => _assign.HandleAsync(id, request, ct);

    [HttpGet("{id:guid}/work-updates")]
    public Task<IReadOnlyList<WorkUpdateDto>> WorkUpdates(Guid id, CancellationToken ct) =>
        _getWorkUpdates.HandleAsync(id, ct);

    [HttpPost("{id:guid}/work-updates")]
    public async Task<ActionResult<WorkUpdateDto>> AddWorkUpdate(
        Guid id,
        [FromBody] CreateWorkUpdateRequest request,
        CancellationToken ct)
    {
        var update = await _createWorkUpdate.HandleAsync(id, request, ct);
        return CreatedAtAction(nameof(WorkUpdates), new { id }, update);
    }

    [HttpPost("{id:guid}/work-updates/time")]
    public async Task<ActionResult<WorkUpdateDto>> LogWorkTime(
        Guid id,
        [FromBody] LogWorkTimeRequest request,
        CancellationToken ct)
    {
        var update = await _logWorkTime.HandleAsync(id, request, ct);
        return CreatedAtAction(nameof(WorkUpdates), new { id }, update);
    }

    [HttpPost("{id:guid}/accept")]
    public Task<ReportDetailDto> Accept(
        Guid id,
        [FromBody] AcceptTaskRequest request,
        CancellationToken ct) =>
        _status.HandleAsync(id,
            new ChangeStatusRequest("InProgress", null, request.RowVersion), ct);

    [HttpPost("{id:guid}/hold")]
    public Task<ReportDetailDto> Hold(
        Guid id,
        [FromBody] HoldTaskRequest request,
        CancellationToken ct) =>
        _status.HandleAsync(id,
            new ChangeStatusRequest("OnHold", request.Note, request.RowVersion), ct);

    [HttpPost("{id:guid}/resume")]
    public Task<ReportDetailDto> Resume(
        Guid id,
        [FromBody] ResumeTaskRequest request,
        CancellationToken ct) =>
        _status.HandleAsync(id,
            new ChangeStatusRequest("InProgress", request.Note, request.RowVersion), ct);

    [HttpPost("{id:guid}/submit")]
    public Task<ReportDetailDto> SubmitForVerification(
        Guid id,
        [FromBody] SubmitForVerificationRequest request,
        CancellationToken ct) =>
        _status.HandleAsync(id,
            new ChangeStatusRequest(
                "PendingVerification", request.Note, request.RowVersion, request.EvidenceMediaIds), ct);

    [HttpPost("{id:guid}/resolve")]
    public Task<ReportDetailDto> Resolve(
        Guid id,
        [FromBody] VerificationDecisionRequest request,
        CancellationToken ct) => _verification.ResolveAsync(id, request, ct);

    [HttpPost("{id:guid}/return-to-work")]
    public Task<ReportDetailDto> ReturnToWork(
        Guid id,
        [FromBody] VerificationDecisionRequest request,
        CancellationToken ct) => _verification.ReturnToWorkAsync(id, request, ct);

    [HttpPatch("{id:guid}/status")]
    public Task<ReportDetailDto> ChangeStatus(
        Guid id,
        [FromBody] ChangeStatusRequest request,
        CancellationToken ct) => _status.HandleAsync(id, request, ct);

    [HttpPatch("{id:guid}/priority")]
    public Task<ReportDetailDto> SetPriority(
        Guid id,
        [FromBody] SetPriorityRequest request,
        CancellationToken ct) => _priority.HandleAsync(id, request, ct);

    [HttpPost("{id:guid}/withdraw")]
    public Task<ReportDetailDto> Withdraw(
        Guid id,
        [FromBody] WithdrawReportRequest request,
        CancellationToken ct) => _withdraw.HandleAsync(id, request, ct);

    [HttpPost("{id:guid}/feedback")]
    public Task<ReportDetailDto> SubmitFeedback(
        Guid id,
        [FromBody] SubmitFeedbackRequest request,
        CancellationToken ct) => _feedback.HandleAsync(id, request, ct);
}
