import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../l10n/l10n.dart';
import '../logger.dart';

@pragma('vm:entry-point')
Future<void> uniFixFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  // FCM renders `notification` payloads in the OS. Inbox sync happens on resume
  // or next app start; no token, payload logging, or duplicate inbox insert here.
}

typedef PushTokenRegistered =
    Future<void> Function(String token, String platform);
typedef PushTokenRemoved = Future<void> Function(String token);
typedef PushOpenReport = void Function(String reportId);
typedef PushMessageReceived = void Function(RemoteMessage message);

class PushNotifications {
  PushNotifications({
    required this.onTokenRegistered,
    required this.onTokenRemoved,
    required this.onOpenReport,
    required this.onMessage,
    this.currentStrings,
  });

  static const String _androidChannelId = 'unifix_alerts';
  static const String _androidChannelName = 'UniFix alerts';
  static const String _androidChannelDescription =
      'Report updates and assigned work';

  final PushTokenRegistered onTokenRegistered;
  final PushTokenRemoved onTokenRemoved;
  final PushOpenReport onOpenReport;
  final PushMessageReceived onMessage;
  final AppStrings Function()? currentStrings;

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _messaging;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  bool _initialized = false;
  bool _registered = false;
  String? _currentToken;

  String get _platform {
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    return 'web';
  }

  Future<void> init() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    if (_initialized) return;

    try {
      await Firebase.initializeApp();
      final FirebaseMessaging messaging = FirebaseMessaging.instance;
      _messaging = messaging;

      final NotificationSettings permission = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      appLog.debug('Push permission: ${permission.authorizationStatus}');

      await messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: false,
        sound: false,
      );

      await _initLocalNotifications();

      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        onMessage(message);
        unawaited(_showForeground(message));
      });
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        _openMessage,
      );
      // v17 `register`/`onRegistered` returns FID; this app uses FCM tokens.
      // ignore: deprecated_member_use
      _tokenRefreshSubscription = messaging.onTokenRefresh.listen((
        token,
      ) async {
        _currentToken = token;
        if (!_registered) return;
        try {
          await onTokenRegistered(token, _platform);
        } catch (error) {
          appLog.error(
            'Push token refresh registration failed',
            error.runtimeType,
          );
        }
      });

      FirebaseMessaging.onBackgroundMessage(
        uniFixFirebaseMessagingBackgroundHandler,
      );
      final RemoteMessage? initial = await messaging.getInitialMessage();
      if (initial != null) _openMessage(initial);

      _initialized = true;
    } catch (error) {
      // In-app notifications must remain usable without Firebase configuration.
      appLog.error('OS push initialization skipped', error.runtimeType);
    }
  }

  Future<void> _initLocalNotifications() async {
    const AndroidInitializationSettings android = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const DarwinInitializationSettings iOS = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const InitializationSettings settings = InitializationSettings(
      android: android,
      iOS: iOS,
    );

    await _local.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _openReportId(response.payload);
      },
    );

    final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _androidChannelId,
        _androidChannelName,
        description: _androidChannelDescription,
        importance: Importance.high,
      ),
    );
  }

  Future<void> registerForCurrentUser() async {
    if (!_initialized || _messaging == null) return;
    try {
      // ignore: deprecated_member_use
      final String? token = await _messaging!.getToken();
      if (token == null || token.isEmpty) return;
      _currentToken = token;
      await onTokenRegistered(token, _platform);
      _registered = true;
    } catch (error) {
      appLog.error('Push token registration failed', error.runtimeType);
    }
  }

  Future<void> unregister() async {
    if (!_initialized || _messaging == null) return;
    final FirebaseMessaging messaging = _messaging!;
    // ignore: deprecated_member_use
    final String? token = _currentToken ?? await messaging.getToken();
    _registered = false;
    _currentToken = null;

    if (token != null && token.isNotEmpty) {
      try {
        await onTokenRemoved(token);
      } catch (error) {
        appLog.error('Push token server removal failed', error.runtimeType);
      }
    }

    try {
      // ignore: deprecated_member_use
      await messaging.deleteToken();
    } catch (error) {
      appLog.error('Push token local removal failed', error.runtimeType);
    }
  }

  Future<void> _showForeground(RemoteMessage message) async {
    final RemoteNotification? notification = message.notification;
    if (notification == null) return;

    final int id = (message.messageId ?? notification.title ?? 'unifix')
        .hashCode
        .remainder(0x7fffffff);
    final strings = currentStrings?.call() ?? AppStrings.en;
    final title = notification.title ?? strings.appName;
    await _local.show(
      id: id,
      title: strings.alertTitle(title),
      body: strings.alertBody(title, notification.body ?? ''),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannelId,
          _androidChannelName,
          channelDescription: _androidChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: _reportId(message),
    );
  }

  void _openMessage(RemoteMessage message) {
    _openReportId(_reportId(message));
    onMessage(message);
  }

  void _openReportId(String? reportId) {
    final String id = (reportId ?? '').trim();
    if (id.isEmpty) return;
    onOpenReport(id);
  }

  static String _reportId(RemoteMessage message) =>
      message.data['reportId']?.toString() ?? '';

  Future<void> dispose() async {
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenRefreshSubscription?.cancel();
  }
}
