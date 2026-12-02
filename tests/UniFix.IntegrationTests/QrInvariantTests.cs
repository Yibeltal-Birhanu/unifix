using Npgsql;
using Xunit;

namespace UniFix.IntegrationTests;

/// <summary>
/// Database-level guarantees for QR lifecycle. Each probe runs in a rolled-back
/// transaction so the demo database stays unchanged (INV-08 and INV-09).
/// </summary>
public sealed class QrInvariantTests
{
    private const string WsuId = "00000000-0000-0000-0000-000000000001";
    private const string WsuLocationId = "00000000-0000-0000-0000-000000000404";

    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres;Include Error Detail=true";

    [Fact]
    public async Task Only_one_active_code_is_allowed_per_location()
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync();
        await using var tx = await connection.BeginTransactionAsync();

        try
        {
            await ExecuteAsync(connection, tx,
                "update facility_qr_codes set is_active = false, revoked_at = now(), " +
                "revoke_reason = 'integration probe' where location_id = @loc and is_active",
                ("loc", Guid.Parse(WsuLocationId)));

            await ExecuteAsync(connection, tx,
                "insert into facility_qr_codes (location_id, university_id, token_hash, token_hint) " +
                "values (@loc, @uni, digest(gen_random_uuid()::text, 'sha256'), 'AAAAA')",
                ("loc", Guid.Parse(WsuLocationId)), ("uni", Guid.Parse(WsuId)));

            var error = await Assert.ThrowsAsync<PostgresException>(() => ExecuteAsync(
                connection,
                tx,
                "insert into facility_qr_codes (location_id, university_id, token_hash, token_hint) " +
                "values (@loc, @uni, digest(gen_random_uuid()::text, 'sha256'), 'BBBBB')",
                ("loc", Guid.Parse(WsuLocationId)),
                ("uni", Guid.Parse(WsuId))));

            Assert.Equal("23505", error.SqlState);
            Assert.Contains("ux_qr_one_active_per_location", error.ConstraintName);
        }
        finally
        {
            await tx.RollbackAsync();
        }
    }

    [Fact]
    public async Task Revoked_codes_require_a_revocation_timestamp()
    {
        var error = await Assert.ThrowsAsync<PostgresException>(() => ProbeAsync(
            "insert into facility_qr_codes " +
            "(location_id, university_id, token_hash, token_hint, is_active) " +
            "values (@loc, @uni, digest(gen_random_uuid()::text, 'sha256'), 'CCCCC', false)"));

        Assert.Equal("23514", error.SqlState);
        Assert.Contains("ck_qr_revoked_consistency", error.ConstraintName);
    }

    [Fact]
    public async Task Printable_label_column_is_installed_by_migration()
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync();

        await using var cmd = new NpgsqlCommand(
            "select count(*) from information_schema.columns " +
            "where table_name = 'facility_qr_codes' and column_name = 'label_pdf'",
            connection);
        Assert.Equal(1, Convert.ToInt32(await cmd.ExecuteScalarAsync()));
    }

    private static async Task ProbeAsync(string sql)
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync();
        await using var tx = await connection.BeginTransactionAsync();
        try
        {
            await ExecuteAsync(connection, tx, sql,
                ("loc", Guid.Parse(WsuLocationId)), ("uni", Guid.Parse(WsuId)));
        }
        finally
        {
            await tx.RollbackAsync();
        }
    }

    private static async Task ExecuteAsync(
        NpgsqlConnection connection,
        NpgsqlTransaction tx,
        string sql,
        params (string Name, object Value)[] parameters)
    {
        await using var cmd = new NpgsqlCommand(sql, connection, tx);
        foreach (var (name, value) in parameters)
            cmd.Parameters.AddWithValue(name, value);
        await cmd.ExecuteNonQueryAsync();
    }
}
