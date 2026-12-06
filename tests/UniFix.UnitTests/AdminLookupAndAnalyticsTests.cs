using UniFix.Application.Analytics;
using UniFix.Application.Auth;
using UniFix.Application.Common;
using UniFix.Application.Lookups;
using UniFix.Application.Reports;
using UniFix.Domain;

namespace UniFix.UnitTests;

public sealed class AdminLookupAndAnalyticsTests
{
    [Theory]
    [InlineData("elec", "ELEC")]
    [InlineData(" it-01 ", "IT-01")]
    [InlineData("plumb_2", "PLUMB_2")]
    public void Department_and_category_codes_normalize_to_uppercase(string input, string expected)
    {
        Assert.Equal(expected, AdminLookupRules.RequireCode(input));
    }

    [Theory]
    [InlineData("")]
    [InlineData("A")]
    [InlineData("BAD CODE")]
    [InlineData("TOO_LONG_CODE_12345")]
    public void Invalid_codes_throw_validation_error(string input)
    {
        var ex = Assert.Throws<AppException>(() => AdminLookupRules.RequireCode(input));
        Assert.Equal(422, ex.StatusCode);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-5)]
    [InlineData(8761)]
    public void Invalid_sla_hours_throw_validation_error(int hours)
    {
        var ex = Assert.Throws<AppException>(() => AdminLookupRules.RequireSlaHours(hours));
        Assert.Equal(422, ex.StatusCode);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(24)]
    [InlineData(8760)]
    public void Valid_sla_hours_are_accepted(int hours)
    {
        Assert.Equal(hours, AdminLookupRules.RequireSlaHours(hours));
    }

    [Fact]
    public void Median_computes_odd_and_even_sets()
    {
        Assert.Equal(0, AnalyticsCalculator.Median([]));
        Assert.Equal(5.0, AnalyticsCalculator.Median([10.0, 2.0, 5.0]));
        Assert.Equal(6.5, AnalyticsCalculator.Median([10.0, 2.0, 5.0, 8.0]));
    }

    [Fact]
    public void Csv_escaping_quotes_commas_and_neutralizes_formulas()
    {
        Assert.Equal("\"Room 101, Block A\"", AnalyticsCalculator.EscapeCsv("Room 101, Block A"));
        Assert.Equal("'=SUM(A1:A2)", AnalyticsCalculator.EscapeCsv("=SUM(A1:A2)"));
        Assert.Equal("\"'=1+1, test\"", AnalyticsCalculator.EscapeCsv("=1+1, test"));
        Assert.Equal("\"Said \"\"fixed\"\"\"", AnalyticsCalculator.EscapeCsv("Said \"fixed\""));
    }

    [Fact]
    public void Open_status_helper_excludes_terminal_states()
    {
        Assert.True(AnalyticsCalculator.IsOpen(ReportStatus.Submitted));
        Assert.True(AnalyticsCalculator.IsOpen(ReportStatus.PendingVerification));
        Assert.True(AnalyticsCalculator.IsOpen(ReportStatus.Reopened));
        Assert.False(AnalyticsCalculator.IsOpen(ReportStatus.Resolved));
        Assert.False(AnalyticsCalculator.IsOpen(ReportStatus.Rejected));
        Assert.False(AnalyticsCalculator.IsOpen(ReportStatus.Withdrawn));
    }

    [Theory]
    [InlineData("wsu", "WSU")]
    [InlineData(" bdu ", "BDU")]
    public void University_code_normalizes_to_uppercase_letters(string input, string expected)
    {
        Assert.Equal(expected, UpdateUniversitySettingsHandler.NormalizeUniversityCode(input));
    }

    [Theory]
    [InlineData("")]
    [InlineData("A")]
    [InlineData("WSU1")]
    [InlineData("TOOLONGCODE")]
    public void Invalid_university_code_throws_validation_error(string input)
    {
        var ex = Assert.Throws<AppException>(
            () => UpdateUniversitySettingsHandler.NormalizeUniversityCode(input));
        Assert.Equal(422, ex.StatusCode);
    }

    [Fact]
    public void University_priority_sla_overrides_default_caps()
    {
        var university = new University
        {
            UrgentSlaHours = 1,
            HighSlaHours = 6,
            NormalSlaHours = 2,
            LowSlaHours = 48
        };

        Assert.Equal(1, ReportRules.PriorityCapHours(PriorityLevel.Urgent, university));
        Assert.Equal(6, ReportRules.PriorityCapHours(PriorityLevel.High, university));
        Assert.Equal(2, ReportRules.PriorityCapHours(PriorityLevel.Normal, university));
        Assert.Equal(48, ReportRules.PriorityCapHours(PriorityLevel.Low, university));
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    [InlineData(8761)]
    public void Invalid_priority_sla_hours_throw_validation_error(int hours)
    {
        var ex = Assert.Throws<AppException>(
            () => UpdateUniversitySettingsHandler.RequirePrioritySlaHours(hours, "normalSlaHours"));
        Assert.Equal(422, ex.StatusCode);
    }
}
