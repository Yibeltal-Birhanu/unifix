import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/l10n/l10n.dart';
import '../core/push/push_notifications.dart';
import '../core/roles.dart';
import '../core/router.dart';
import '../providers/auth_providers.dart';
import '../providers/inbox_providers.dart';

final Provider<PushNotifications>
pushNotificationsProvider = Provider<PushNotifications>((Ref ref) {
  return PushNotifications(
    currentStrings: () => ref.read(stringsProvider),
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
          isTechnicianRole(roles) && !isReportingMember(roles);
      final String location =
          '${technicianOnly ? '/tasks' : '/reports'}/${Uri.encodeComponent(reportId)}';
      ref.read(routerProvider).go(location);
      ref.invalidate(inboxProvider);
    },
  );
});
