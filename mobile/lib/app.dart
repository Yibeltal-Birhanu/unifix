import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/l10n/l10n.dart';
import 'core/l10n/wolaytta_localizations.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'providers/auth_providers.dart';
import 'providers/push_providers.dart';

class UniFixApp extends ConsumerStatefulWidget {
  const UniFixApp({super.key});

  @override
  ConsumerState<UniFixApp> createState() => _UniFixAppState();
}

class _UniFixAppState extends ConsumerState<UniFixApp> {
  final AppLinks _links = AppLinks();
  StreamSubscription<Uri>? _subscription;

  @override
  void initState() {
    super.initState();
    _handleInitialLink();
    unawaited(_initPush());
    _subscription = _links.uriLinkStream.listen(
      _handleLink,
      onError: (Object _) {
        // A malformed link must not take down the app.
      },
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(ref.read(pushNotificationsProvider).dispose());
    super.dispose();
  }

  Future<void> _initPush() async {
    try {
      await ref.read(pushNotificationsProvider).init();
      if (ref.read(authControllerProvider).isAuthenticated) {
        await ref.read(pushNotificationsProvider).registerForCurrentUser();
      }
    } catch (error) {
      // OS push is optional; in-app notifications remain available.
    }
  }

  Future<void> _registerPushIfAuthenticated(AuthState state) async {
    if (!state.isAuthenticated) return;
    try {
      final push = ref.read(pushNotificationsProvider);
      await push.init();
      await push.registerForCurrentUser();
    } catch (_) {
      // Push registration must not block sign-in or report access.
    }
  }

  Future<void> _handleInitialLink() async {
    try {
      final Uri? uri = await _links.getInitialLink();
      if (uri != null) _handleLink(uri);
    } catch (_) {
      // Deep links are optional on platforms that do not support them.
    }
  }

  void _handleLink(Uri uri) {
    if (kIsWeb) return;
    final List<String> segments = uri.pathSegments;
    final int index = segments.indexOf('f');
    if (index < 0 || index + 1 >= segments.length) return;
    final String token = segments[index + 1];
    if (token.isEmpty) return;
    ref.read(routerProvider).go('/facilities/${Uri.encodeComponent(token)}');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (
      AuthState? previous,
      AuthState next,
    ) {
      if (next.isAuthenticated && previous?.isAuthenticated != true) {
        unawaited(_registerPushIfAuthenticated(next));
      }
    });

    final GoRouter router = ref.watch(routerProvider);
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final AppStrings l10n = ref.watch(stringsProvider);
    final AppLanguage appLanguage = ref.watch(appLanguageProvider);
    return MaterialApp.router(
      title: l10n.appName,
      debugShowCheckedModeBanner: false,
      locale: Locale(appLanguage.code),
      supportedLocales: <Locale>[
        for (final AppLanguage language in AppLanguage.values)
          Locale(language.code),
      ],
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        ...wolayttaDelegates,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildAppTheme(),
      darkTheme: buildDarkAppTheme(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
