namespace UniFix.Application.Common;

/// <summary>
/// An expected, client-facing failure. The API turns this into an RFC 9457 problem
/// document with a stable machine-readable code.
/// </summary>
public sealed class AppException : Exception
{
    public int StatusCode { get; }
    public string Code { get; }
    public IReadOnlyDictionary<string, string[]>? Errors { get; }

    public AppException(int statusCode, string code, string message,
        IReadOnlyDictionary<string, string[]>? errors = null)
        : base(message)
    {
        StatusCode = statusCode;
        Code = code;
        Errors = errors;
    }

    public static AppException NotFound(string code, string message) => new(404, code, message);

    public static AppException Forbidden(string message = "You are not allowed to perform this action.")
        => new(403, "forbidden", message);

    public static AppException Validation(string field, string message)
        => new(422, "validation_failed", message,
            new Dictionary<string, string[]> { [field] = new[] { message } });

    public static AppException Conflict(string code, string message) => new(409, code, message);
}
