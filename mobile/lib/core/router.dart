import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/l10n.dart';
import '../core/roles.dart';
import '../features/alerts/alerts_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/password_screens.dart';
import '../features/auth/register_screen.dart';
import '../features/facility/facility_screen.dart';
import '../features/home/home_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/reports/report_detail_screen.dart';
import '../features/reports/report_form_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/scan/scan_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/technician/tasks_screen.dart';
import '../providers/auth_providers.dart';
import '../providers/report_providers.dart';
import '../widgets/app_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

/// The phone is student + technician only. Admins use the web dashboard.
String homeLocationFor(AuthState auth) {
  final List<String> roles = auth.user?.roles ?? const <String>[];
  if (roles.contains('Technician')) return '/tasks';
  if (isReportingMember(roles)) return '/home';
  return '/unsupported';
}

bool _isStudentOnlyLocation(String location) {
  return location == '/home' ||
      location == '/reports' ||
      location.startsWith('/reports/') ||
      location == '/scan' ||
      location == '/alerts' ||
      location == '/report/new' ||
      location.startsWith('/facilities/');
}

bool _isTechnicianOnlyLocation(String location) {
  return location == '/tasks' ||
      location.startsWith('/tasks/') ||
      location == '/history';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authControllerProvider, (
      AuthState? previous,
      AuthState next,
    ) {
      notifyListeners();
    });
  }

  bool _introFinished = false;
  void finishIntro() {
    if (_introFinished) return;
    _introFinished = true;
    notifyListeners();
  }

  String? redirect(Ref ref, GoRouterState state) {
    final AuthState auth = ref.read(authControllerProvider);
    final String location = state.matchedLocation;

    if (!_introFinished && location == '/splash') return null;
    if (auth.status == AuthStatus.initializing) {
      return location == '/splash' ? null : '/splash';
    }

    final bool onLogin = location == '/login';
    final bool onSignUp = location == '/register';
    final bool onRecovery =
        location == '/forgot-password' || location == '/reset-password';
    // A scanned /f/{token} deep link resolves anonymously, so show the facility card
    // even before sign-in. Reporting from there still requires authentication.
    final bool onFacility = location.startsWith('/facilities/');
    if (!auth.isAuthenticated) {
      return onLogin || onSignUp || onRecovery || onFacility ? null : '/login';
    }

    if (onLogin || onSignUp || onRecovery || location == '/splash') {
      return homeLocationFor(auth);
    }

    final List<String> roles = auth.user?.roles ?? const <String>[];
    if (!isReportingMember(roles) && !roles.contains('Technician')) {
      return location == '/unsupported' ? null : '/unsupported';
    }
    if (roles.contains('Technician')) {
      if (location.startsWith('/reports/')) {
        return '/tasks/${location.split('/').last}';
      }
      if (_isStudentOnlyLocation(location)) return homeLocationFor(auth);
    } else if (_isTechnicianOnlyLocation(location)) {
      if (location.startsWith('/tasks/')) {
        return '/reports/${location.split('/').last}';
      }
      return homeLocationFor(auth);
    }
    return null;
  }
}

final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final _RouterRefreshNotifier notifier = _RouterRefreshNotifier(ref);

  final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: (BuildContext context, GoRouterState state) =>
        notifier.redirect(ref, state),
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (BuildContext context, GoRouterState state) =>
            SplashScreen(onReady: notifier.finishIntro),
      ),
      GoRoute(
        path: '/login',
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (BuildContext context, GoRouterState state) =>
            const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (BuildContext context, GoRouterState state) =>
            const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (BuildContext context, GoRouterState state) =>
            ResetPasswordScreen(
              initialToken: state.uri.queryParameters['token'],
            ),
      ),
      GoRoute(
        path: '/change-password',
        builder: (BuildContext context, GoRouterState state) =>
            const ChangePasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell navigationShell,
            ) {
              return AppShell(navigationShell: navigationShell);
            },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/home',
                builder: (BuildContext context, GoRouterState state) =>
                    const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/reports',
                builder: (BuildContext context, GoRouterState state) =>
                    const ReportsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/scan',
                builder: (BuildContext context, GoRouterState state) =>
                    const ScanScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/alerts',
                builder: (BuildContext context, GoRouterState state) =>
                    const AlertsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/profile',
                builder: (BuildContext context, GoRouterState state) =>
                    const ProfileScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/tasks',
                builder: (BuildContext context, GoRouterState state) =>
                    const TasksScreen(tab: TechnicianTaskTab.active),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/history',
                builder: (BuildContext context, GoRouterState state) =>
                    const TasksScreen(tab: TechnicianTaskTab.history),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/reports/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) {
          return ReportDetailScreen(reportId: state.pathParameters['id'] ?? '');
        },
      ),
      GoRoute(
        path: '/tasks/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) {
          return ReportDetailScreen(reportId: state.pathParameters['id'] ?? '');
        },
      ),
      GoRoute(
        path: '/unsupported',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) => L10nConsumer(
          builder: (BuildContext context, AppStrings l10n) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.admin_panel_settings_outlined, size: 44),
                      const SizedBox(height: 16),
                      Text(l10n.useWebDashboardTitle),
                      const SizedBox(height: 8),
                      Text(
                        l10n.useWebDashboardMessage,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      GoRoute(
        path: '/facilities/:token',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) {
          return FacilityScreen(token: state.pathParameters['token'] ?? '');
        },
      ),
      GoRoute(
        path: '/report/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (BuildContext context, GoRouterState state) {
          return ReportFormScreen(token: state.uri.queryParameters['token']);
        },
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) {
      return L10nConsumer(
        builder: (BuildContext context, AppStrings l10n) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.pageNotFoundTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.explore_off_outlined, size: 44),
                    const SizedBox(height: 16),
                    Text(l10n.pageNotFoundMessage),
                    const SizedBox(height: 20),
                    OutlinedButton(
                      onPressed: () => context.go(
                        homeLocationFor(ref.read(authControllerProvider)),
                      ),
                      child: Text(l10n.goToHome),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  ref.onDispose(() {
    notifier.dispose();
    router.dispose();
  });

  return router;
});
