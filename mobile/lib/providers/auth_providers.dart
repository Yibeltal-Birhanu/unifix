import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/api/token_store.dart';
import '../core/logger.dart';
import '../models/user.dart';

final Provider<TokenStore> tokenStoreProvider = Provider<TokenStore>((Ref ref) {
  return TokenStore();
});

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  final ApiClient client = ApiClient(tokenStore: ref.watch(tokenStoreProvider));
  ref.onDispose(() => client.onSessionExpired = null);
  return client;
});

enum AuthStatus { initializing, authenticated, unauthenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.isOffline = false,
    this.message,
  });

  final AuthStatus status;
  final User? user;
  final bool isOffline;
  final String? message;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    bool? isOffline,
    String? message,
    bool clearMessage = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isOffline: isOffline ?? this.isOffline,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._api) : super(const AuthState(status: AuthStatus.initializing)) {
    _api.onSessionExpired = _onSessionExpired;
  }

  final ApiClient _api;

  Future<void> init() async {
    final bool restored = await _api.restoreSession();
    if (!mounted) return;
    if (!restored) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    final User? cached = await _api.cachedUser();
    try {
      final User user = await _api.me();
      await _api.cacheUser(user);
      if (!mounted) return;
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.isNetwork && cached != null) {
        // Keep the cached profile visible while offline.
        state = AuthState(
          status: AuthStatus.authenticated,
          user: cached,
          isOffline: true,
        );
        return;
      }
      if (!error.isNetwork) {
        await _api.clearSession();
      }
      if (!mounted) return;
      state = AuthState(
        status: AuthStatus.unauthenticated,
        message: error.isTimeout
            ? ApiException.timeoutMessage
            : error.isNetwork
            ? 'No connection. Check your internet and sign in again.'
            : null,
      );
    } catch (error) {
      appLog.error('Session restore failed', error);
      if (!mounted) return;
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> login({required String identifier, required String password}) async {
    state = state.copyWith(clearMessage: true);
    final AuthSession session = await _api.login(
      identifier: identifier,
      password: password,
    );
    await _api.cacheUser(session.user);
    if (!mounted) return;
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  Future<void> logout() async {
    await _api.logout();
    if (!mounted) return;
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void _onSessionExpired() {
    if (!mounted) return;
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      message: 'Your session expired. Please sign in again.',
    );
  }
}

final StateNotifierProvider<AuthController, AuthState> authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((Ref ref) {
  final AuthController controller = AuthController(ref.watch(apiClientProvider));
  controller.init();
  return controller;
});
