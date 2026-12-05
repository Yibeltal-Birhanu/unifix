using UniFix.Application.Notifications;

namespace UniFix.UnitTests;

public sealed class NotificationCursorTests
{
    [Fact]
    public void Roundtrips_timestamp_and_id()
    {
        var at = new DateTime(2026, 6, 5, 12, 30, 0, DateTimeKind.Utc);
        var id = Guid.Parse("00000000-0000-0000-0000-000000000abc");

        var decoded = NotificationCursor.Decode(NotificationCursor.Encode(at, id));

        Assert.NotNull(decoded);
        Assert.Equal(at, decoded!.Value.CreatedAt);
        Assert.Equal(id, decoded.Value.Id);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    [InlineData("not-base64!!!")]
    [InlineData("dGhpcyBpcyBub3QgYSBjdXJzb3I")]
    public void Rejects_missing_or_malformed_cursors(string? cursor)
    {
        Assert.Null(NotificationCursor.Decode(cursor));
    }

    [Fact]
    public void Decodes_urlsafe_base64()
    {
        // Ticks and id containing '+' '/' '=' must survive a URL round trip.
        var at = new DateTime(638846790000000000, DateTimeKind.Utc);
        var id = Guid.Parse("ffffffff-ffff-ffff-ffff-ffffffffffff");

        var encoded = NotificationCursor.Encode(at, id);

        Assert.DoesNotContain('+', encoded);
        Assert.DoesNotContain('/', encoded);
        Assert.NotNull(NotificationCursor.Decode(encoded));
    }
}
