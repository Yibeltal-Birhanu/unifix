using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Npgsql;
using UniFix.Application.Abstractions;
using UniFix.Application.Notifications;
using UniFix.Domain;
using UniFix.Infrastructure.Labels;
using UniFix.Infrastructure.Media;
using UniFix.Infrastructure.Notifications;
using UniFix.Infrastructure.Persistence;
using UniFix.Infrastructure.Reporting;
using UniFix.Infrastructure.Security;
using UniFix.Infrastructure.Storage;

namespace UniFix.Infrastructure;

public static class DependencyInjection
{
    public static IServiceCollection AddInfrastructure(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        services.AddHttpContextAccessor();
        services.AddScoped<ITenantProvider, HttpTenantProvider>();
        services.AddScoped<ICurrentUser, HttpCurrentUser>();

        var rawConnectionString = configuration.GetConnectionString("Default")
            ?? throw new InvalidOperationException("ConnectionStrings:Default is not configured.");
        var connectionString = NormalizePostgresConnectionString(rawConnectionString);

        // PostgreSQL enums are not automatically understood by Npgsql; each one used by a
        // mapped property must be registered so it round-trips as the CLR enum.
        var dataSourceBuilder = new NpgsqlDataSourceBuilder(connectionString);
        dataSourceBuilder.MapEnum<RoleName>("user_role");
        dataSourceBuilder.MapEnum<ReportStatus>("report_status");
        dataSourceBuilder.MapEnum<PriorityLevel>("priority_level");
        dataSourceBuilder.MapEnum<LocationType>("location_type");
        dataSourceBuilder.MapEnum<MediaKind>("media_kind");
        dataSourceBuilder.EnableUnmappedTypes();
        var dataSource = dataSourceBuilder.Build();
        services.AddSingleton(dataSource);

        services.AddDbContext<UniFixDbContext>(options =>
            options.UseNpgsql(dataSource));

        services.AddScoped<IUniFixDbContext>(sp => sp.GetRequiredService<UniFixDbContext>());
        services.AddScoped<DatabaseInitializer>();

        services.AddSingleton<IPasswordHasher, BcryptPasswordHasher>();
        services.Configure<AppUrlOptions>(configuration.GetSection("App"));
        services.AddSingleton<IQrLabelService, QrLabelService>();
        services.AddSingleton<ITokenService>(sp =>
            new JwtTokenService(sp.GetRequiredService<IOptions<JwtOptions>>().Value));
        services.AddScoped<IReportReferenceGenerator, ReportReferenceGenerator>();

        services.Configure<MediaStorageOptions>(configuration.GetSection("Media"));
        services.Configure<MediaUrlOptions>(configuration.GetSection("Media"));
        // services.AddSingleton<IMediaStorage, FileMediaStorage>(); // optional local-disk rollback
        services.AddSingleton<IMediaStorage, DbMediaStorage>();
        services.AddSingleton<IMediaUrlSigner, HmacMediaUrlSigner>();
        services.AddSingleton<IReportImageProcessor, ImageSharpReportImageProcessor>();
        services.AddSingleton<IPushSender, FirebasePushSender>();
        services.AddScoped<PushOutboxProcessor>();
        services.AddHostedService<PushOutboxWorker>();

        return services;
    }

    private static string NormalizePostgresConnectionString(string value)
    {
        if (!value.StartsWith("postgres://", StringComparison.OrdinalIgnoreCase) &&
            !value.StartsWith("postgresql://", StringComparison.OrdinalIgnoreCase))
        {
            return value;
        }

        var uri = new Uri(value);
        var userInfo = uri.UserInfo.Split(':', 2);
        var builder = new NpgsqlConnectionStringBuilder
        {
            Host = uri.Host,
            Port = uri.IsDefaultPort ? 5432 : uri.Port,
            Database = uri.AbsolutePath.TrimStart('/'),
            Username = Uri.UnescapeDataString(userInfo[0]),
            Password = userInfo.Length > 1 ? Uri.UnescapeDataString(userInfo[1]) : string.Empty,
            SslMode = SslMode.Require
        };

        if (!string.IsNullOrEmpty(uri.Query))
        {
            foreach (var part in uri.Query.TrimStart('?').Split('&', StringSplitOptions.RemoveEmptyEntries))
            {
                var kv = part.Split('=', 2);
                if (kv.Length == 2 &&
                    kv[0].Equals("sslmode", StringComparison.OrdinalIgnoreCase) &&
                    Enum.TryParse<SslMode>(Uri.UnescapeDataString(kv[1]), ignoreCase: true, out var parsedSsl))
                {
                    builder.SslMode = parsedSsl;
                }
            }
        }

        return builder.ConnectionString;
    }
}
