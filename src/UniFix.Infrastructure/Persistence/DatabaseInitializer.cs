using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace UniFix.Infrastructure.Persistence;

/// <summary>
/// Schema-first by design: db/schema.sql is the single source of truth for a fresh
/// database, db/seed.sql adds the WSU demo data, and db/migrations/*.sql are
/// idempotent deltas replayed on every boot so an existing database is upgraded
/// without a separate migration step.
/// </summary>
public sealed class DatabaseInitializer
{
    private const string MigrationsFolder = "migrations";

    private readonly UniFixDbContext _db;
    private readonly ILogger<DatabaseInitializer> _logger;

    public DatabaseInitializer(UniFixDbContext db, ILogger<DatabaseInitializer> logger)
    {
        _db = db;
        _logger = logger;
    }

    public async Task InitializeAsync(CancellationToken ct)
    {
        await _db.Database.OpenConnectionAsync(ct);
        try
        {
            var hasSchema = await ScalarAsync<bool>(
                "select to_regclass('public.universities') is not null", ct);

            if (!hasSchema)
            {
                _logger.LogInformation("UniFix schema not found; applying db/schema.sql");
                await ExecuteScriptAsync("schema.sql", ct);
            }

            var hasTenants = await ScalarAsync<bool>("select exists (select 1 from universities)", ct);
            if (!hasTenants)
            {
                _logger.LogInformation("UniFix schema is empty; applying db/seed.sql");
                await ExecuteScriptAsync("seed.sql", ct);
            }

            await ApplyMigrationsAsync(ct);
        }
        finally
        {
            await _db.Database.CloseConnectionAsync();
        }
    }

    private async Task ApplyMigrationsAsync(CancellationToken ct)
    {
        var folder = FindDirectory(MigrationsFolder);
        var files = folder is null
            ? Array.Empty<string>()
            : Directory.GetFiles(folder, "*.sql").OrderBy(x => x, StringComparer.Ordinal).ToArray();

        if (files.Length == 0) return;

        await ExecuteNonQueryAsync(
            "create table if not exists schema_migrations (" +
            "name text primary key, applied_at timestamptz not null default now())", ct);

        foreach (var file in files)
        {
            var name = Path.GetFileName(file);
            var applied = await ScalarAsync<bool>(
                "select exists (select 1 from schema_migrations where name = @name)", ct,
                ("@name", name));

            if (applied) continue;

            _logger.LogInformation("Applying UniFix migration {Migration}", name);
            var sql = await File.ReadAllTextAsync(file, ct);
            // One statement per command: a multi-statement batch runs in an implicit
            // transaction, and 011 adds enum values it also uses (Postgres 55P04).
            // Like psql -f, a failed file leaves earlier statements applied; every
            // migration is idempotent and only records itself when it completes.
            foreach (var statement in SqlScript.Split(sql))
            {
                await ExecuteNonQueryAsync(statement, ct);
            }
            await ExecuteNonQueryAsync(
                "insert into schema_migrations (name) values (@name) on conflict do nothing", ct,
                ("@name", name));
        }
    }

    private async Task<T> ScalarAsync<T>(string sql, CancellationToken ct,
        params (string Name, object Value)[] parameters)
    {
        await using var cmd = _db.Database.GetDbConnection().CreateCommand();
        cmd.CommandText = sql;
        foreach (var (name, value) in parameters)
        {
            var parameter = cmd.CreateParameter();
            parameter.ParameterName = name;
            parameter.Value = value;
            cmd.Parameters.Add(parameter);
        }

        var result = await cmd.ExecuteScalarAsync(ct);
        return (T)Convert.ChangeType(result!, typeof(T));
    }

    private Task ExecuteNonQueryAsync(string sql, CancellationToken ct,
        params (string Name, object Value)[] parameters) =>
        ExecuteAsync(sql, ct, parameters);

    private Task ExecuteScriptAsync(string fileName, CancellationToken ct)
    {
        var path = FindScript(fileName)
            ?? throw new FileNotFoundException(
                $"Could not find {fileName}. Set UNIFIX_DB_SCRIPTS to the folder containing schema.sql and seed.sql.");
        return ExecuteAsync(File.ReadAllText(path), ct);
    }

    private async Task ExecuteAsync(string sql, CancellationToken ct,
        params (string Name, object Value)[] parameters)
    {
        await using var cmd = _db.Database.GetDbConnection().CreateCommand();
        cmd.CommandText = sql;
        cmd.CommandTimeout = 300;
        foreach (var (name, value) in parameters)
        {
            var parameter = cmd.CreateParameter();
            parameter.ParameterName = name;
            parameter.Value = value;
            cmd.Parameters.Add(parameter);
        }
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static string? FindScript(string fileName)
    {
        var configured = Environment.GetEnvironmentVariable("UNIFIX_DB_SCRIPTS");
        if (!string.IsNullOrWhiteSpace(configured))
        {
            var candidate = Path.Combine(configured, fileName);
            if (File.Exists(candidate)) return candidate;
        }

        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        for (var depth = 0; depth < 10 && dir is not null; depth++, dir = dir.Parent)
        {
            var candidate = Path.Combine(dir.FullName, "db", fileName);
            if (File.Exists(candidate)) return candidate;
        }

        return null;
    }

    private static string? FindDirectory(string folderName)
    {
        var configured = Environment.GetEnvironmentVariable("UNIFIX_DB_SCRIPTS");
        if (!string.IsNullOrWhiteSpace(configured))
        {
            var candidate = Path.Combine(configured, folderName);
            if (Directory.Exists(candidate)) return candidate;
        }

        var dir = new DirectoryInfo(AppContext.BaseDirectory);
        for (var depth = 0; depth < 10 && dir is not null; depth++, dir = dir.Parent)
        {
            var candidate = Path.Combine(dir.FullName, "db", folderName);
            if (Directory.Exists(candidate)) return candidate;
        }

        return null;
    }
}
