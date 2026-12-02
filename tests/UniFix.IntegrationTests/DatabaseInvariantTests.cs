using Npgsql;
using Xunit;

namespace UniFix.IntegrationTests;

/// <summary>
/// Exercises the database-level invariants that application guards alone cannot
/// guarantee. Point UNIFIX_TEST_CONNECTION at a disposable seeded database in CI.
/// </summary>
public sealed class DatabaseInvariantTests
{
    private const string WsuId = "00000000-0000-0000-0000-000000000001";
    private const string DuId = "00000000-0000-0000-0000-000000000002";
    private const string DuStudentId = "00000000-0000-0000-0000-000000000109";
    private const string WsuLocationId = "00000000-0000-0000-0000-000000000404";
    private const string WsuCategoryId = "00000000-0000-0000-0000-000000000601";

    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres;Include Error Detail=true";

    [Fact]
    public async Task Composite_foreign_key_blocks_a_cross_tenant_reporter()
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync();
        await using var tx = await connection.BeginTransactionAsync();

        try
        {
            await using var cmd = new NpgsqlCommand(
                "insert into reports (university_id, reference_number, reporter_id, location_id, " +
                "category_id, title, description) values " +
                "(@uni, 'WSU-TEST-CROSS-TENANT', @reporter, @location, @category, " +
                "'Cross tenant probe', 'This insert must be rejected by the composite foreign key.')",
                connection, tx);
            cmd.Parameters.AddWithValue("uni", Guid.Parse(WsuId));
            cmd.Parameters.AddWithValue("reporter", Guid.Parse(DuStudentId));
            cmd.Parameters.AddWithValue("location", Guid.Parse(WsuLocationId));
            cmd.Parameters.AddWithValue("category", Guid.Parse(WsuCategoryId));

            var error = await Assert.ThrowsAsync<PostgresException>(() => cmd.ExecuteNonQueryAsync());
            Assert.Equal("23503", error.SqlState);
            Assert.Contains("fk_reports_reporter", error.ConstraintName);
        }
        finally
        {
            await tx.RollbackAsync();
        }
    }

    [Fact]
    public async Task Report_history_is_append_only()
    {
        // A failed statement aborts its transaction, so probe UPDATE and DELETE in
        // separate transactions.
        var updateError = await Assert.ThrowsAsync<PostgresException>(() => ProbeAsync(
            "update report_history set note = 'tampered' " +
            "where id = (select min(id) from report_history)"));
        Assert.Equal("P0001", updateError.SqlState);
        Assert.Contains("append-only", updateError.MessageText);

        var deleteError = await Assert.ThrowsAsync<PostgresException>(() => ProbeAsync(
            "delete from report_history where id = (select min(id) from report_history)"));
        Assert.Equal("P0001", deleteError.SqlState);
    }

    private static async Task ProbeAsync(string sql)
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync();
        await using var tx = await connection.BeginTransactionAsync();
        try
        {
            await using var cmd = new NpgsqlCommand(sql, connection, tx);
            await cmd.ExecuteNonQueryAsync();
        }
        finally
        {
            await tx.RollbackAsync();
        }
    }

    [Fact]
    public async Task Second_tenant_and_platform_superadmin_are_seeded()
    {
        await using var connection = new NpgsqlConnection(ConnectionString);
        await connection.OpenAsync();

        var duUsers = await ScalarAsync<int>(connection,
            $"select count(*) from users where university_id = '{DuId}' and deleted_at is null");
        Assert.Equal(2, duUsers);

        var superAdmins = await ScalarAsync<int>(connection,
            "select count(*) from users where university_id is null " +
            "and email = 'super@unifix.local' and deleted_at is null");
        Assert.Equal(1, superAdmins);

        var hasResetTokens = await ScalarAsync<bool>(connection,
            "select to_regclass('public.password_reset_tokens') is not null");
        Assert.True(hasResetTokens);

        var lockoutColumns = await ScalarAsync<int>(connection,
            "select count(*) from information_schema.columns " +
            "where table_name = 'users' and column_name in ('failed_login_count', 'locked_until')");
        Assert.Equal(2, lockoutColumns);
    }

    private static async Task<T> ScalarAsync<T>(NpgsqlConnection connection, string sql)
    {
        await using var cmd = new NpgsqlCommand(sql, connection);
        var result = await cmd.ExecuteScalarAsync();
        return (T)Convert.ChangeType(result!, typeof(T));
    }
}
