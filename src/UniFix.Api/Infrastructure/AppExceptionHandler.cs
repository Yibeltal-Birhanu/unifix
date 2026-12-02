using System.Text.Json;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.EntityFrameworkCore;
using UniFix.Application.Common;

namespace UniFix.Api.Infrastructure;

/// <summary>
/// Translates expected failures into RFC 9457 problem+json documents with a stable
/// machine-readable <c>code</c>. Unknown exceptions become a generic 500 without leaking
/// internals.
/// </summary>
public sealed class AppExceptionHandler : IExceptionHandler
{
    private readonly ILogger<AppExceptionHandler> _logger;

    public AppExceptionHandler(ILogger<AppExceptionHandler> logger) => _logger = logger;

    public async ValueTask<bool> TryHandleAsync(
        HttpContext context,
        Exception exception,
        CancellationToken cancellationToken)
    {
        var (status, code, title, errors) = exception switch
        {
            AppException app => (app.StatusCode, app.Code, app.Message, app.Errors),
            DbUpdateConcurrencyException => (409, "stale_row",
                "This record changed since you opened it. Refresh and try again.", null),
            BadHttpRequestException bad => (bad.StatusCode, "bad_request",
                "The request could not be read.", null),
            _ => (500, "server_error", "Something went wrong on our side.", null)
        };

        if (status >= 500)
            _logger.LogError(exception, "Unhandled exception for {Path}", context.Request.Path);

        context.Response.StatusCode = status;
        context.Response.ContentType = "application/problem+json";

        var payload = new Dictionary<string, object?>
        {
            ["type"] = $"https://unifix.local/errors/{code}",
            ["title"] = title,
            ["status"] = status,
            ["code"] = code,
            ["traceId"] = context.TraceIdentifier
        };

        if (errors is { Count: > 0 })
            payload["errors"] = errors;

        await context.Response.WriteAsync(
            JsonSerializer.Serialize(payload, new JsonSerializerOptions
            {
                PropertyNamingPolicy = JsonNamingPolicy.CamelCase
            }),
            cancellationToken);

        return true;
    }
}
