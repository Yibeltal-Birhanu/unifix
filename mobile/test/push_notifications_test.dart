import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/push/push_notifications.dart';

void main() {
  test(
    'push is a safe no-op when Firebase is unavailable or uninitialized',
    () async {
      var called = false;
      final push = PushNotifications(
        onTokenRegistered: (String token, String platform) async {
          called = true;
        },
        onTokenRemoved: (String token) async {
          called = true;
        },
        onOpenReport: (String reportId) {
          called = true;
        },
        onMessage: (_) {
          called = true;
        },
      );

      // Unsupported platforms return from init; uninitialized register/remove are
      // no-ops. No Firebase project or OS permission is required for in-app use.
      await push.init();
      await push.registerForCurrentUser();
      await push.unregister();
      await push.dispose();

      expect(called, isFalse);
    },
  );
}
