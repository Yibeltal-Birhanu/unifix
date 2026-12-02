using UniFix.Application.Common;
using UniFix.Application.Reports;
using UniFix.Domain;

namespace UniFix.UnitTests;

public sealed class EvidenceRulesTests
{
    private static readonly Guid TechnicianId = Guid.Parse("00000000-0000-0000-0000-000000000104");
    private static readonly Guid ReportId = Guid.Parse("00000000-0000-0000-0000-000000000701");
    private static readonly Guid CompletionId = Guid.Parse("00000000-0000-0000-0000-000000000c01");
    private static readonly Guid OtherReportId = Guid.Parse("00000000-0000-0000-0000-000000000c02");
    private static readonly Guid OtherTechnicianId = Guid.Parse("00000000-0000-0000-0000-000000000c03");

    [Fact]
    public void Accepts_own_completion_photos_for_this_report()
    {
        var result = EvidenceRules.Validate(
            [CompletionId],
            [Media(CompletionId, ReportId, TechnicianId)],
            TechnicianId);

        Assert.Equal(new[] { CompletionId }, result);
    }

    [Fact]
    public void Falls_back_to_own_existing_completion_photo()
    {
        var result = EvidenceRules.Validate(
            null,
            [Media(CompletionId, ReportId, TechnicianId)],
            TechnicianId);

        Assert.Equal(new[] { CompletionId }, result);
    }

    [Fact]
    public void Rejects_a_photo_from_another_report()
    {
        var ex = Assert.Throws<AppException>(() => EvidenceRules.Validate(
            [OtherReportId],
            [Media(CompletionId, ReportId, TechnicianId)],
            TechnicianId));

        Assert.Equal(422, ex.StatusCode);
        Assert.Equal("validation_failed", ex.Code);
    }

    [Fact]
    public void Rejects_another_technicians_photo()
    {
        var ex = Assert.Throws<AppException>(() => EvidenceRules.Validate(
            [OtherTechnicianId],
            [Media(OtherTechnicianId, ReportId, OtherTechnicianId)],
            TechnicianId));

        Assert.Equal(422, ex.StatusCode);
    }

    [Fact]
    public void Rejects_submission_without_any_completion_photo()
    {
        var ex = Assert.Throws<AppException>(() => EvidenceRules.Validate(
            null, [], TechnicianId));

        Assert.Equal(422, ex.StatusCode);
        Assert.Equal("evidenceMediaIds", ex.Errors!.Keys.Single());
    }

    private static ReportMedia Media(Guid id, Guid reportId, Guid uploaderId) => new()
    {
        Id = id,
        UniversityId = Guid.Parse("00000000-0000-0000-0000-000000000001"),
        ReportId = reportId,
        UploadedById = uploaderId,
        Kind = MediaKind.Completion,
        StorageKey = id.ToString("N"),
        ContentType = "image/jpeg",
        ByteSize = 1024,
        CreatedAt = DateTime.UtcNow
    };
}
