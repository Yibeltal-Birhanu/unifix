using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Application.Notifications;
using UniFix.Domain;
using UniFix.Infrastructure.Persistence;
using Xunit;

namespace UniFix.IntegrationTests;

public sealed class PushOutboxProcessorTests
{
    private static string ConnectionString =>
        Environment.GetEnvironmentVariable("UNIFIX_TEST_CONNECTION")
        ?? "Host=localhost;Port=55432;Database=unifix;Username=postgres;Password=postgres";

    [Fact]
    public async Task Sends_due_push_to_all_user_devices_and_marks_sent()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var notificationId = Guid.NewGuid();
        var outboxId = await SeedPendingAsync(db, notificationId, universityId, userId);
        var device1 = NewDevice(universityId, userId, "test-fcm-token-1-" + Guid.NewGuid().ToString("N"));
        var device2 = NewDevice(universityId, userId, "test-fcm-token-2-" + Guid.NewGuid().ToString("N"));
        db.DeviceTokens.AddRange(device1, device2);
        await db.SaveChangesAsync();

        var sender = new FakePushSender { IsConfigured = true };
        var processor = new PushOutboxProcessor(db, sender);

        try
        {
            await processor.ProcessDueAsync(ct: CancellationToken.None);

            var sentMessage1 = Assert.Single(sender.Messages, m => m.Token == device1.Token);
            var sentMessage2 = Assert.Single(sender.Messages, m => m.Token == device2.Token);
            Assert.Equal("Report updated", sentMessage1.Title);
            Assert.Equal("WSU-TEST: Check projector", sentMessage1.Body);
            Assert.Equal(notificationId.ToString(), sentMessage1.Data["notificationId"]);
            Assert.Equal("StatusChanged", sentMessage1.Data["type"]);
            Assert.Equal(string.Empty, sentMessage1.Data["reportId"]);
            Assert.Equal(string.Empty, sentMessage1.Data["reportReference"]);
            Assert.Equal(sentMessage1.Title, sentMessage2.Title);

            var saved = await db.NotificationOutbox
                .AsNoTracking()
                .SingleAsync(o => o.Id == outboxId);
            Assert.Equal("Sent", saved.Status);
            Assert.NotNull(saved.SentAt);
            Assert.Null(saved.LastError);
            Assert.Equal(0, saved.Attempts);
        }
        finally
        {
            await CleanupAsync(universityId, userId, notificationId, device1.Token, device2.Token);
        }
    }

    [Fact]
    public async Task No_registered_device_leaves_push_pending_not_sent()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var notificationId = Guid.NewGuid();
        var outboxId = await SeedPendingAsync(db, notificationId, universityId, userId);
        var sender = new FakePushSender { IsConfigured = true };

        try
        {
            await new PushOutboxProcessor(db, sender).ProcessDueAsync(ct: CancellationToken.None);

            var saved = await db.NotificationOutbox
                .AsNoTracking()
                .SingleAsync(o => o.Id == outboxId);
            Assert.Equal("Pending", saved.Status);
            Assert.Equal("no_registered_devices", saved.LastError);
            Assert.Null(saved.SentAt);
            Assert.Empty(sender.Messages);
        }
        finally
        {
            await CleanupAsync(universityId, userId, notificationId, null, null);
        }
    }

    [Fact]
    public async Task Transient_fcm_failure_retries_with_backoff_and_keeps_inbox_row()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var notificationId = Guid.NewGuid();
        var outboxId = await SeedPendingAsync(db, notificationId, universityId, userId);
        var token = "test-fcm-retry-" + Guid.NewGuid().ToString("N");
        db.DeviceTokens.Add(NewDevice(universityId, userId, token));
        await db.SaveChangesAsync();

        var sender = new FakePushSender
        {
            IsConfigured = true,
            Failure = new InvalidOperationException("fcm_temporarily_down"),
        };

        try
        {
            var before = DateTime.UtcNow;
            await new PushOutboxProcessor(db, sender).ProcessDueAsync(ct: CancellationToken.None);

            var saved = await db.NotificationOutbox
                .AsNoTracking()
                .SingleAsync(o => o.Id == outboxId);
            Assert.Equal("Pending", saved.Status);
            Assert.Equal(1, saved.Attempts);
            Assert.True(saved.NextAttemptAt > before);
            Assert.Contains("fcm_temporarily_down", saved.LastError);
            Assert.True(await db.Notifications.IgnoreQueryFilters()
                .AnyAsync(n => n.Id == notificationId));
        }
        finally
        {
            await CleanupAsync(universityId, userId, notificationId, token, null);
        }
    }

    [Fact]
    public async Task Invalid_fcm_token_is_removed_but_transient_failure_does_not_remove_tokens()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var notificationId = Guid.NewGuid();
        await SeedPendingAsync(db, notificationId, universityId, userId);
        var token = "test-fcm-invalid-" + Guid.NewGuid().ToString("N");
        db.DeviceTokens.Add(NewDevice(universityId, userId, token));
        await db.SaveChangesAsync();

        var sender = new FakePushSender
        {
            IsConfigured = true,
            Failure = new PushTokenInvalidException(),
        };

        try
        {
            await new PushOutboxProcessor(db, sender).ProcessDueAsync(ct: CancellationToken.None);
            Assert.False(await db.DeviceTokens.AnyAsync(d => d.Token == token));
            Assert.True(await db.Notifications.IgnoreQueryFilters()
                .AnyAsync(n => n.Id == notificationId));
        }
        finally
        {
            await CleanupAsync(universityId, userId, notificationId, token, null);
        }
    }

    [Fact]
    public async Task Partial_device_success_marks_sent_and_removes_only_invalid_tokens()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var notificationId = Guid.NewGuid();
        var outboxId = await SeedPendingAsync(db, notificationId, universityId, userId);
        var valid = NewDevice(universityId, userId, "test-fcm-valid-" + Guid.NewGuid().ToString("N"));
        var invalid = NewDevice(universityId, userId, "test-fcm-invalid-" + Guid.NewGuid().ToString("N"));
        db.DeviceTokens.AddRange(valid, invalid);
        await db.SaveChangesAsync();

        var sender = new FakePushSender { IsConfigured = true };
        sender.FailureFor = message =>
            message.Token == invalid.Token ? new PushTokenInvalidException() : null;

        try
        {
            await new PushOutboxProcessor(db, sender).ProcessDueAsync(ct: CancellationToken.None);

            Assert.True(await db.DeviceTokens.AnyAsync(d => d.Token == valid.Token));
            Assert.False(await db.DeviceTokens.AnyAsync(d => d.Token == invalid.Token));
            var saved = await db.NotificationOutbox.AsNoTracking().SingleAsync(o => o.Id == outboxId);
            Assert.Equal("Sent", saved.Status);
            Assert.Contains("partial_delivery", saved.LastError);
        }
        finally
        {
            await CleanupAsync(universityId, userId, notificationId, valid.Token, invalid.Token);
        }
    }

    [Fact]
    public async Task Firebase_not_configured_leaves_outbox_untouched()
    {
        await using var db = CreateDb();
        var (universityId, userId) = await SeedRecipientAsync(db);
        var notificationId = Guid.NewGuid();
        var outboxId = await SeedPendingAsync(db, notificationId, universityId, userId);
        var sender = new FakePushSender { IsConfigured = false };

        try
        {
            await new PushOutboxProcessor(db, sender).ProcessDueAsync(ct: CancellationToken.None);

            var saved = await db.NotificationOutbox
                .AsNoTracking()
                .SingleAsync(o => o.Id == outboxId);
            Assert.Equal("Pending", saved.Status);
            Assert.Equal(0, saved.Attempts);
            Assert.Empty(sender.Messages);
        }
        finally
        {
            await CleanupAsync(universityId, userId, notificationId, null, null);
        }
    }

    private static UniFixDbContext CreateDb()
    {
        var options = new DbContextOptionsBuilder<UniFixDbContext>()
            .UseNpgsql(ConnectionString)
            .Options;
        return new UniFixDbContext(options, new TestTenant());
    }

    private static async Task<(Guid UniversityId, Guid UserId)> SeedRecipientAsync(UniFixDbContext db)
    {
        var universityId = await db.Universities
            .IgnoreQueryFilters()
            .Select(u => u.Id)
            .FirstAsync();
        var userId = await db.Users
            .IgnoreQueryFilters()
            .Where(u => u.UniversityId == universityId)
            .Select(u => u.Id)
            .FirstAsync();
        return (universityId, userId);
    }

    private static async Task<long> SeedPendingAsync(
        UniFixDbContext db,
        Guid notificationId,
        Guid universityId,
        Guid userId)
    {
        db.Notifications.Add(new Notification
        {
            Id = notificationId,
            UniversityId = universityId,
            UserId = userId,
            Type = NotificationType.StatusChanged,
            Title = "Report updated",
            Body = "WSU-TEST: Check projector",
            CreatedAt = DateTime.UtcNow,
        });
        db.NotificationOutbox.Add(new NotificationOutbox
        {
            NotificationId = notificationId,
            Channel = "Push",
            Status = "Pending",
            NextAttemptAt = DateTime.UtcNow.AddSeconds(-1),
        });
        await db.SaveChangesAsync();
        return await db.NotificationOutbox
            .Where(o => o.NotificationId == notificationId)
            .Select(o => o.Id)
            .SingleAsync();
    }

    private static DeviceToken NewDevice(Guid universityId, Guid userId, string token) => new()
    {
        UniversityId = universityId,
        UserId = userId,
        Platform = "android",
        Token = token,
        CreatedAt = DateTime.UtcNow,
        UpdatedAt = DateTime.UtcNow,
        LastSeenAt = DateTime.UtcNow,
    };

    private static async Task CleanupAsync(
        Guid universityId,
        Guid userId,
        Guid notificationId,
        string? token1,
        string? token2)
    {
        await using var db = CreateDb();
        var tokens = new List<string>();
        if (token1 != null) tokens.Add(token1);
        if (token2 != null) tokens.Add(token2);
        if (tokens.Count > 0)
        {
            await db.DeviceTokens
                .Where(d => tokens.Contains(d.Token))
                .ExecuteDeleteAsync();
        }
        await db.NotificationOutbox
            .Where(o => o.NotificationId == notificationId)
            .ExecuteDeleteAsync();
        await db.Notifications
            .IgnoreQueryFilters()
            .Where(n => n.Id == notificationId)
            .ExecuteDeleteAsync();
    }

    private sealed class FakePushSender : IPushSender
    {
        public bool IsConfigured { get; set; }
        public Exception? Failure { get; set; }
        public Func<PushMessage, Exception?>? FailureFor { get; set; }
        public List<PushMessage> Messages { get; } = new();

        public Task SendAsync(PushMessage message, CancellationToken ct)
        {
            if (Failure != null) return Task.FromException(Failure);
            var selectiveFailure = FailureFor?.Invoke(message);
            if (selectiveFailure != null) return Task.FromException(selectiveFailure);
            Messages.Add(message);
            return Task.CompletedTask;
        }
    }

    private sealed class TestTenant : ITenantProvider
    {
        public Guid UniversityId => Guid.Empty;
    }
}
