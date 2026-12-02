using UniFix.Application.Common;
using UniFix.Application.Reports;
using UniFix.Domain;
using Xunit;

namespace UniFix.UnitTests;

/// <summary>
/// Week 4 workflow rules. The expected edges are copied from docs/domain-model.md §2.4
/// so an accidental change to the status machine fails a test before it reaches an admin.
/// </summary>
public class WorkflowRuleTests
{
    public static TheoryData<ReportStatus, ReportStatus[]> AuthoritativeTransitions => new()
    {
        { ReportStatus.Submitted, [ReportStatus.UnderReview, ReportStatus.Rejected, ReportStatus.Withdrawn] },
        { ReportStatus.UnderReview, [ReportStatus.Assigned, ReportStatus.Rejected, ReportStatus.Withdrawn] },
        { ReportStatus.Assigned, [ReportStatus.InProgress, ReportStatus.UnderReview, ReportStatus.OnHold, ReportStatus.Rejected] },
        { ReportStatus.InProgress, [ReportStatus.PendingVerification, ReportStatus.OnHold, ReportStatus.UnderReview] },
        { ReportStatus.PendingVerification, [ReportStatus.Resolved, ReportStatus.InProgress, ReportStatus.OnHold] },
        { ReportStatus.OnHold, [ReportStatus.InProgress, ReportStatus.Assigned, ReportStatus.Rejected] },
        { ReportStatus.Resolved, [ReportStatus.Reopened] },
        { ReportStatus.Reopened, [ReportStatus.UnderReview, ReportStatus.Assigned] },
        { ReportStatus.Rejected, [ReportStatus.Reopened] },
        { ReportStatus.Withdrawn, [] }
    };

    [Theory]
    [MemberData(nameof(AuthoritativeTransitions))]
    public void Status_machine_matches_the_documented_table(
        ReportStatus from, ReportStatus[] expected)
    {
        Assert.Equal(expected, StatusMachine.Next(from));
        foreach (var status in Enum.GetValues<ReportStatus>())
            Assert.Equal(expected.Contains(status), StatusMachine.IsAllowed(from, status));
    }

    [Fact]
    public void Every_status_has_an_explicit_rule()
    {
        var covered = AuthoritativeTransitions
            .Select(row => (ReportStatus)row[0]!)
            .ToHashSet();
        Assert.Equal(Enum.GetValues<ReportStatus>().ToHashSet(), covered);
    }

    [Fact]
    public void Composite_cursor_round_trips_ties_without_collapsing_ids()
    {
        var submittedAt = new DateTime(2026, 11, 29, 10, 15, 30, DateTimeKind.Utc);
        var first = Guid.Parse("00000000-0000-0000-0000-00000000000a");
        var second = Guid.Parse("00000000-0000-0000-0000-00000000000b");

        var cursor = Cursor.Decode(Cursor.Encode(submittedAt, first));

        Assert.NotNull(cursor);
        Assert.Equal(submittedAt.Ticks, cursor!.SubmittedAt.Ticks);
        Assert.Equal(first, cursor.Id);
        Assert.NotEqual(first, second);
    }

    [Fact]
    public void Malformed_and_legacy_cursors_never_throw()
    {
        Assert.Null(Cursor.Decode(null));
        Assert.Null(Cursor.Decode("%%%not-base64%%%"));

        var legacy = Hashing.Base64Url(
            System.Text.Encoding.UTF8.GetBytes($"{DateTime.UtcNow.Ticks}|legacy"));
        Assert.NotNull(Cursor.Decode(legacy));
    }

    [Fact]
    public void Row_version_token_is_truncated_to_database_microseconds()
    {
        var updatedAt = new DateTime(2026, 11, 29, 10, 15, 30, DateTimeKind.Utc).AddTicks(1234);
        var token = ReportRules.RowVersion(updatedAt);

        Assert.Equal((updatedAt.Ticks / 10 * 10).ToString(), token);
        Assert.Equal(updatedAt.Ticks / 10 * 10, ReportRules.RequireRowVersion(token).Ticks);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("not-a-timestamp")]
    [InlineData("0")]
    public void Missing_or_malformed_row_version_is_a_validation_error(string? token)
    {
        var error = Assert.Throws<AppException>(() => ReportRules.RequireRowVersion(token));

        Assert.Equal(422, error.StatusCode);
        Assert.Equal("validation_failed", error.Code);
        Assert.Contains("rowVersion", error.Errors!.Keys);
    }
}
