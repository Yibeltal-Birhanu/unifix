using UniFix.Application.Common;
using UniFix.Contracts;

namespace UniFix.Application.Reports;

/// <summary>
/// Non-blocking warning: an open report already exists at the same location for the
/// same category. Uses the same role-scoped list query as the rest of the app, so a
/// student sees only their own reports and a technician only assigned work.
/// </summary>
public sealed class GetDuplicateHintHandler
{
    private readonly GetReportsHandler _list;

    public GetDuplicateHintHandler(GetReportsHandler list) => _list = list;

    public async Task<DuplicateHintDto> HandleAsync(
        Guid locationId, Guid categoryId, CancellationToken ct)
    {
        if (locationId == Guid.Empty || categoryId == Guid.Empty)
            throw AppException.Validation("locationId", "A location and category are required.");

        var page = await _list.HandleAsync(new ReportListQuery(
            ReportRules.OpenStatuses, null, categoryId, locationId, null, false, null, 1), ct);

        var latest = page.Items.FirstOrDefault();
        return new DuplicateHintDto(
            page.Total > 0,
            page.Total,
            latest?.ReferenceNumber,
            latest?.SubmittedAt);
    }
}
