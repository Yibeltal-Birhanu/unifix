using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Npgsql;
using UniFix.Application.Abstractions;
using UniFix.Domain;
using UniFix.Infrastructure.Labels;
using UniFix.Infrastructure.Media;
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

        var connectionString = configuration.GetConnectionString("Default")
            ?? throw new InvalidOperationException("ConnectionStrings:Default is not configured.");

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
        services.AddSingleton<IMediaStorage, FileMediaStorage>();
        services.AddSingleton<IMediaUrlSigner, HmacMediaUrlSigner>();
        services.AddSingleton<IReportImageProcessor, ImageSharpReportImageProcessor>();

        return services;
    }
}
