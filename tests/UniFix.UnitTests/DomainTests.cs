using UniFix.Application.Facilities;
using UniFix.Application.Reports;
using UniFix.Domain;
using Xunit;

namespace UniFix.UnitTests;

public class StatusMachineTests
{
    [Theory]
    [InlineData(ReportStatus.Submitted, ReportStatus.UnderReview)]
    [InlineData(ReportStatus.UnderReview, ReportStatus.Assigned)]
    [InlineData(ReportStatus.Assigned, ReportStatus.InProgress)]
    [InlineData(ReportStatus.InProgress, ReportStatus.PendingVerification)]
    [InlineData(ReportStatus.PendingVerification, ReportStatus.Resolved)]
    [InlineData(ReportStatus.Resolved, ReportStatus.Reopened)]
    [InlineData(ReportStatus.Submitted, ReportStatus.Withdrawn)]
    public void Allows_expected_transitions(ReportStatus from, ReportStatus to)
    {
        Assert.True(StatusMachine.IsAllowed(from, to));
    }

    [Theory]
    [InlineData(ReportStatus.Submitted, ReportStatus.Resolved)]
    [InlineData(ReportStatus.Assigned, ReportStatus.Resolved)]
    [InlineData(ReportStatus.InProgress, ReportStatus.Resolved)]
    [InlineData(ReportStatus.Resolved, ReportStatus.Assigned)]
    [InlineData(ReportStatus.Rejected, ReportStatus.Assigned)]
    [InlineData(ReportStatus.Withdrawn, ReportStatus.Assigned)]
    public void Rejects_illegal_transitions(ReportStatus from, ReportStatus to)
    {
        Assert.False(StatusMachine.IsAllowed(from, to));
    }

    [Fact]
    public void Withdrawn_has_no_outgoing_edges()
    {
        Assert.Empty(StatusMachine.Next(ReportStatus.Withdrawn));
    }

    [Theory]
    [InlineData(PriorityLevel.Urgent, 4)]
    [InlineData(PriorityLevel.High, 24)]
    [InlineData(PriorityLevel.Normal, 72)]
    [InlineData(PriorityLevel.Low, 168)]
    public void Priority_caps_sla(PriorityLevel priority, int hours)
    {
        Assert.Equal(hours, ReportRules.PriorityCapHours(priority));
    }
}

public class QrTokenTests
{
    [Fact]
    public void Crockford_produces_twenty_chars_from_thirteen_bytes()
    {
        var token = Crockford.Encode(new byte[13]);
        Assert.Equal(20, token.Length);
        Assert.DoesNotContain("U", token);
        Assert.DoesNotContain("I", token);
        Assert.DoesNotContain("L", token);
        Assert.DoesNotContain("O", token);
    }

    [Theory]
    [InlineData("UF-ABCDE-12345-67890-QWERTY", "UF-ABCDE-12345-67890-QWERTY")]
    [InlineData("https://unifix.local/f/UF-ABCDE-12345-67890-QWERTY", "UF-ABCDE-12345-67890-QWERTY")]
    public void Normalizes_urls_to_bare_tokens(string raw, string expected)
    {
        Assert.Equal(expected, QrToken.Normalize(raw));
    }
}
