import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/push/push_notifications.dart';
import '../core/router.dart';
import '../providers/auth_providers.dart';
import '../providers/inbox_providers.dart';

final Provider<PushNotifications>
pushNotificationsProvider = Provider<PushNotifications>((Ref ref) {
  return PushNotifications(
    onTokenRegistered: (String token, String platform) {
      return ref
          .read(apiClientProvider)
          .registerPushToken(token: token, platform: platform);
    },
    onTokenRemoved: (String token) {
      return ref.read(apiClientProvider).removePushToken(token);
    },
    onMessage: (_) {
      ref.invalidate(inboxProvider);
      ref.invalidate(unreadBadgeProvider);
    },
    onOpenReport: (String reportId) {
      final List<String> roles =
          ref.read(authControllerProvider).user?.roles ?? const <String>[];
      final bool technicianOnly =
          roles.contains('Technician') && !roles.contains('Student');
      final String location =
          '${technicianOnly ? '/tasks' : '/reports'}/${Uri.encodeComponent(reportId)}';
      ref.read(routerProvider).go(location);
      ref.invalidate(inboxProvider);
    },
  );
});
