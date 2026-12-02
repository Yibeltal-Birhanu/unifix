using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Facilities;
using UniFix.Contracts;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1")]
public sealed class FacilitiesController : ControllerBase
{
    private readonly ResolveFacilityHandler _resolve;
    private readonly GenerateQrHandler _generate;
    private readonly RevokeQrHandler _revoke;
    private readonly GetQrMetadataHandler _metadata;
    private readonly GetQrLabelHandler _label;

    public FacilitiesController(
        ResolveFacilityHandler resolve,
        GenerateQrHandler generate,
        RevokeQrHandler revoke,
        GetQrMetadataHandler metadata,
        GetQrLabelHandler label)
    {
        _resolve = resolve;
        _generate = generate;
        _revoke = revoke;
        _metadata = metadata;
        _label = label;
    }

    /// <summary>Anonymous QR resolution used by the scanner and the /f/{token} web fallback.</summary>
    [HttpGet("facilities/{token}")]
    [AllowAnonymous]
    public Task<FacilityDto> Resolve(string token, CancellationToken ct) =>
        _resolve.HandleAsync(token, ct);

    /// <summary>Rotate: revokes the current code and returns the new token exactly once.</summary>
    [HttpPost("locations/{locationId:guid}/qr")]
    [Authorize]
    public Task<CreateQrResponse> Generate(Guid locationId, CancellationToken ct) =>
        _generate.HandleAsync(locationId, ct);

    [HttpPost("locations/{locationId:guid}/qr/revoke")]
    [Authorize]
    public async Task<IActionResult> Revoke(
        Guid locationId,
        [FromBody] RevokeRequest? request,
        CancellationToken ct)
    {
        await _revoke.HandleAsync(locationId, request?.Reason, ct);
        return NoContent();
    }

    public sealed record RevokeRequest(string? Reason);

    /// <summary>Metadata for admins. Never returns the raw token.</summary>
    [HttpGet("locations/{locationId:guid}/qr")]
    [Authorize]
    public Task<QrSummaryDto> GetQr(Guid locationId, CancellationToken ct) =>
        _metadata.HandleAsync(locationId, ct);

    /// <summary>Reprintable A6 label; token is embedded in the QR image only.</summary>
    [HttpGet("locations/{locationId:guid}/qr/label.pdf")]
    [Authorize]
    public async Task<IActionResult> DownloadLabel(Guid locationId, CancellationToken ct)
    {
        var (pdf, fileName) = await _label.HandleAsync(locationId, ct);
        return File(pdf, "application/pdf", fileName);
    }
}
