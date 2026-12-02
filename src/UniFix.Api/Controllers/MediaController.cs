using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using UniFix.Application.Reports;

namespace UniFix.Api.Controllers;

[ApiController]
[Route("api/v1/media")]
public sealed class MediaController : ControllerBase
{
    private readonly GetMediaHandler _handler;
    private readonly GetSignedMediaHandler _signed;

    public MediaController(GetMediaHandler handler, GetSignedMediaHandler signed)
    {
        _handler = handler;
        _signed = signed;
    }

    /// <summary>Authorises the caller, then redirects to a 10-minute signed URL.</summary>
    [HttpGet("{id:guid}")]
    [Authorize]
    public async Task<IActionResult> Get(Guid id, CancellationToken ct)
    {
        var url = await _handler.HandleAsync(id, ct);
        return Redirect(url);
    }

    /// <summary>Serves bytes for a signed URL; the HMAC is the capability.</summary>
    [HttpGet("{id:guid}/content")]
    [AllowAnonymous]
    public async Task<IActionResult> Content(
        Guid id, [FromQuery] long expires, [FromQuery] string sig, CancellationToken ct)
    {
        var media = await _signed.HandleAsync(id, expires, sig, ct);
        Response.Headers.CacheControl = "private, max-age=300";
        return File(media.Content, media.ContentType, enableRangeProcessing: true);
    }
}
