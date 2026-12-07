using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using Google.Apis.Auth.OAuth2;
using Microsoft.Extensions.Configuration;
using UniFix.Application.Notifications;

namespace UniFix.Infrastructure.Notifications;

/// <summary>Firebase Cloud Messaging sender. Credentials are never read from repo files.</summary>
public sealed class FirebasePushSender : IPushSender
{
    private const string ServiceAccountJsonSetting = "FIREBASE_SERVICE_ACCOUNT_JSON";
    private readonly string? _serviceAccountJson;
    private FirebaseApp? _app;

    public FirebasePushSender(IConfiguration configuration)
    {
        _serviceAccountJson =
            configuration[ServiceAccountJsonSetting]
            ?? Environment.GetEnvironmentVariable(ServiceAccountJsonSetting);
    }

    public bool IsConfigured => !string.IsNullOrWhiteSpace(_serviceAccountJson);

    public async Task SendAsync(UniFix.Application.Notifications.PushMessage message, CancellationToken ct)
    {
        if (!IsConfigured)
            throw new InvalidOperationException("Firebase push is not configured.");

        var app = EnsureApp();
        var fcmMessage = new Message
        {
            Token = message.Token,
            Notification = new FirebaseAdmin.Messaging.Notification
            {
                Title = message.Title,
                Body = message.Body,
            },
            Data = new Dictionary<string, string>(message.Data),
        };

        try
        {
            await FirebaseMessaging.GetMessaging(app).SendAsync(fcmMessage, ct);
        }
        catch (OperationCanceledException) when (ct.IsCancellationRequested)
        {
            throw;
        }
        catch (FirebaseMessagingException error) when (
            error.MessagingErrorCode == MessagingErrorCode.Unregistered
            || error.MessagingErrorCode == MessagingErrorCode.SenderIdMismatch)
        {
            throw new PushTokenInvalidException();
        }
        catch (Exception error)
        {
            // Do not leak registration token / provider internals into outbox logs.
            var safeDetail = message.Token.Length == 0
                ? error.Message
                : error.Message.Replace(message.Token, "[redacted-token]", StringComparison.Ordinal);
            throw new InvalidOperationException($"FCM send failed: {safeDetail}", error);
        }
    }

    private FirebaseApp EnsureApp()
    {
        if (_app != null) return _app;
        if (FirebaseApp.DefaultInstance != null)
        {
            _app = FirebaseApp.DefaultInstance;
            return _app;
        }

        var credential = GoogleCredential.FromJson(_serviceAccountJson);
        _app = FirebaseApp.Create(new AppOptions { Credential = credential });
        return _app;
    }
}
