using System.Data;
using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;

namespace UniFix.Infrastructure.Reporting;

public sealed class ReportReferenceGenerator : IReportReferenceGenerator
{
    private readonly Persistence.UniFixDbContext _db;

    public ReportReferenceGenerator(Persistence.UniFixDbContext db) => _db = db;

    public async Task<string> NextAsync(Guid universityId, int year, CancellationToken cancellationToken)
    {
        var connection = _db.Database.GetDbConnection();
        var opened = false;

        if (connection.State != ConnectionState.Open)
        {
            await connection.OpenAsync(cancellationToken);
            opened = true;
        }

        try
        {
            await using var cmd = connection.CreateCommand();
            cmd.CommandText = "select next_report_reference(@university_id, @year)";

            var pUniversity = cmd.CreateParameter();
            pUniversity.ParameterName = "university_id";
            pUniversity.Value = universityId;
            cmd.Parameters.Add(pUniversity);

            var pYear = cmd.CreateParameter();
            pYear.ParameterName = "year";
            pYear.Value = year;
            cmd.Parameters.Add(pYear);

            var result = await cmd.ExecuteScalarAsync(cancellationToken);
            return result as string
                ?? throw new InvalidOperationException("next_report_reference returned no value.");
        }
        finally
        {
            if (opened) await connection.CloseAsync();
        }
    }
}
