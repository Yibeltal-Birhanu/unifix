using Microsoft.EntityFrameworkCore;
using UniFix.Application.Abstractions;
using UniFix.Domain;

namespace UniFix.Application.Notifications;

/// <summary>
/// Delivers durable in-app notification outbox rows over OS push. Inbox insertion
/// has already committed; push failure changes only `notification_outbox`.
/// </summary>
public sealed class PushOutboxProcessor
{
    public const int MaxAttempts = 5;
    private const string Pending = "Pending";
    private const string Sent = "Sent";
    private const string Abandoned = "Abandoned";
    private const string Push = "Push";

    private readonly IUniFixDbContext _db;
    private readonly IPushSender _sender;

    public PushOutboxProcessor(IUniFixDbContext db, IPushSender sender)
    {
        _db = db;
        _sender = sender;
    }

    public async Task ProcessDueAsync(int limit = 20, CancellationToken ct = default)
    {
        if (!_sender.IsConfigured) return;

        var due = await _db.NotificationOutbox
            .Where(o => o.Channel == Push
                && o.Status == Pending
                && o.NextAttemptAt <= DateTime.UtcNow)
            .OrderBy(o => o.NextAttemptAt)
            .Take(Math.Clamp(limit, 1, 100))
            .ToListAsync(ct);

        foreach (var item in due)
        {
            ct.ThrowIfCancellationRequested();
            await ProcessOneAsync(item, ct);
        }
    }

    private async Task ProcessOneAsync(NotificationOutbox item, CancellationToken ct)
    {
        var notification = await _db.Notifications
            .IgnoreQueryFilters()
            .FirstOrDefaultAsync(n => n.Id == item.NotificationId, ct);

        if (notification is null)
        {
            item.Status = Abandoned;
            item.LastError = "notification_missing";
            await _db.SaveChangesAsync(ct);
            return;
        }

        var tokens = await _db.DeviceTokens
            .Where(d => d.UserId == notification.UserId
                && d.UniversityId == notification.UniversityId
                && d.RevokedAt == null)
            .Select(d => d.Token)
            .ToListAsync(ct);

        if (tokens.Count == 0)
        {
            // A device can register later. Do not falsely mark push as sent.
            item.LastError = "no_registered_devices";
            await _db.SaveChangesAsync(ct);
            return;
        }

        string? reportReference = null;
        if (notification.ReportId is { } reportId)
        {
            reportReference = await _db.Reports
                .IgnoreQueryFilters()
                .Where(r => r.Id == reportId)
                .Select(r => r.ReferenceNumber)
                .FirstOrDefaultAsync(ct);
        }

        var data = new Dictionary<string, string>
        {
            ["notificationId"] = notification.Id.ToString(),
            ["type"] = notification.Type.ToString(),
            ["reportId"] = notification.ReportId?.ToString() ?? string.Empty,
            ["reportReference"] = reportReference ?? string.Empty,
        };
        var message = new PushMessage(
            Token: string.Empty,
            Title: notification.Title,
            Body: notification.Body,
            Data: data);

        var sentCount = 0;
        var failures = new List<string>();
        var invalidTokens = new List<string>();
        foreach (var token in tokens)
        {
            try
            {
                await _sender.SendAsync(message with { Token = token }, ct);
                sentCount++;
            }
            catch (OperationCanceledException) when (ct.IsCancellationRequested)
            {
                throw;
            }
            catch (PushTokenInvalidException error)
            {
                invalidTokens.Add(token);
                failures.Add(error.Message);
            }
            catch (Exception error)
            {
                failures.Add($"{error.GetType().Name}: {error.Message}");
            }
        }

        if (invalidTokens.Count > 0)
        {
            await _db.DeviceTokens
                .Where(d => invalidTokens.Contains(d.Token))
                .ExecuteDeleteAsync(ct);
        }

        if (sentCount > 0)
        {
            item.Status = Sent;
            item.SentAt = DateTime.UtcNow;
            item.LastError = failures.Count == 0
                ? null
                : Trim($"partial_delivery: {string.Join("; ", failures)}");
            await _db.SaveChangesAsync(ct);
            return;
        }

        item.Attempts++;
        item.LastError = Trim(string.Join("; ", failures));
        if (item.Attempts >= MaxAttempts)
        {
            item.Status = Abandoned;
        }
        else
        {
            var delaySeconds = Math.Min(300, 30 * Math.Pow(2, item.Attempts - 1));
            item.NextAttemptAt = DateTime.UtcNow.AddSeconds(delaySeconds);
        }

        await _db.SaveChangesAsync(ct);
    }

    private static string Trim(string value) =>
        value.Length <= 1000 ? value : value[..1000];
}
