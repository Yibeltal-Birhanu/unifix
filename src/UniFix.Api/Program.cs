using System.Text;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using UniFix.Api.Infrastructure;
using UniFix.Application;
using UniFix.Application.Auth;
using UniFix.Infrastructure;
using UniFix.Infrastructure.Persistence;
using UniFix.Infrastructure.Security;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddOpenApi();

builder.Services.AddProblemDetails();
builder.Services.AddExceptionHandler<AppExceptionHandler>();

builder.Services.AddApplication();
builder.Services.AddInfrastructure(builder.Configuration);

builder.Services.Configure<JwtOptions>(builder.Configuration.GetSection("Jwt"));
builder.Services.Configure<IdentityOptions>(builder.Configuration.GetSection("Identity"));

var jwt = builder.Configuration.GetSection("Jwt").Get<JwtOptions>() ?? new JwtOptions();
if (string.IsNullOrWhiteSpace(jwt.Key) || jwt.Key.Length < 32)
{
    throw new InvalidOperationException(
        "Jwt:Key must be configured with at least 32 characters. Set it in appsettings or an environment variable.");
}

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.MapInboundClaims = false;
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = jwt.Issuer,
            ValidAudience = jwt.Audience,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwt.Key)),
            NameClaimType = "name",
            RoleClaimType = "role",
            ClockSkew = TimeSpan.FromSeconds(30)
        };
    });

builder.Services.AddAuthorization();

// Anonymous identity endpoints are the other abuse surface: credential guessing,
// sign-up spam and reset-mail bombing. Per-IP limits here sit on top of the
// per-account lockout that LoginHandler already applies.
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;

    static RateLimitPartition<string> FixedWindow(HttpContext context, string policy, int permitLimit) =>
        RateLimitPartition.GetFixedWindowLimiter(
            $"{policy}:{context.Connection.RemoteIpAddress?.ToString() ?? "unknown"}",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = permitLimit,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
                QueueProcessingOrder = QueueProcessingOrder.OldestFirst,
                AutoReplenishment = true
            });

    // MVC controllers have no rate-limiter attribute in the shared framework, so the
    // global partitioner picks the policy from the request path.
    options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(context =>
    {
        var path = context.Request.Path;
        if (path.StartsWithSegments("/api/v1/facilities", StringComparison.OrdinalIgnoreCase))
            return FixedWindow(context, "facilities", 30);
        if (path.StartsWithSegments("/api/v1/auth/register", StringComparison.OrdinalIgnoreCase))
            return FixedWindow(context, "register", 10);
        if (path.StartsWithSegments("/api/v1/auth/forgot-password", StringComparison.OrdinalIgnoreCase))
            return FixedWindow(context, "forgot", 5);
        if (path.StartsWithSegments("/api/v1/auth/login", StringComparison.OrdinalIgnoreCase))
            return FixedWindow(context, "login", 15);
        return RateLimitPartition.GetNoLimiter<string>("unlimited");
    });
    options.OnRejected = async (rejection, token) =>
    {
        var response = rejection.HttpContext.Response;
        response.Headers["Retry-After"] = "60";
        response.ContentType = "application/problem+json";
        await response.WriteAsJsonAsync(new
        {
            type = "https://unifix.local/errors/rate_limited",
            title = "Too many attempts. Try again in a minute.",
            status = 429,
            code = "rate_limited",
            traceId = rejection.HttpContext.TraceIdentifier
        }, token);
    };
});

builder.Services.AddCors(options =>
{
    var origins = (builder.Configuration.GetSection("Cors:Origins").Get<string[]>()
            ?? new[] { "http://localhost:5173", "http://localhost:3000" })
        .ToHashSet(StringComparer.OrdinalIgnoreCase);

    var appBaseUrl = builder.Configuration["App:BaseUrl"];
    if (Uri.TryCreate(appBaseUrl, UriKind.Absolute, out var appUri))
    {
        origins.Add(appUri.GetLeftPart(UriPartial.Authority));
    }

    options.AddPolicy("clients", policy => policy
        .WithOrigins(origins.ToArray())
        .AllowAnyHeader()
        .AllowAnyMethod());
});

var app = builder.Build();

app.UseExceptionHandler();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseCors("clients");
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();

// Anonymous probes. Liveness only confirms the process is up; readiness also
// checks that the database is reachable before a load balancer sends traffic.
app.MapGet("/health/live", () => Results.Ok(new { status = "alive" }))
   .WithTags("Health");
app.MapGet("/health/ready", async (IServiceProvider services, CancellationToken ct) =>
{
    await using var scope = services.CreateAsyncScope();
    var db = scope.ServiceProvider.GetRequiredService<UniFixDbContext>();
    return await db.Database.CanConnectAsync(ct)
        ? Results.Ok(new { status = "ready" })
        : Results.Json(new { status = "unavailable" }, statusCode: StatusCodes.Status503ServiceUnavailable);
}).WithTags("Health");

// Apply schema + seed on first boot. Safe to call on every start.
using (var scope = app.Services.CreateScope())
{
    var logger = scope.ServiceProvider.GetRequiredService<ILogger<Program>>();
    try
    {
        var initializer = scope.ServiceProvider.GetRequiredService<DatabaseInitializer>();
        await initializer.InitializeAsync(CancellationToken.None);
    }
    catch (Exception ex)
    {
        logger.LogError(ex, "Database initialization failed. The API will start but data endpoints will fail.");
    }
}

app.Run();

public partial class Program;
