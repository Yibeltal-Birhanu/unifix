import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/api_exception.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/config.dart';
import 'package:unifix_mobile/core/l10n/l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('auth and media use the hosted API unless explicitly overridden', () {
    const expected = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://unifix-api-58jc.onrender.com/api/v1',
    );
    final options = BaseOptions(baseUrl: apiBaseUrl);
    for (final path in ['/auth/login', '/auth/register', '/auth/refresh']) {
      expect(Options().compose(options, path).uri.toString(), '$expected$path');
    }
    final client = ApiClient(tokenStore: TokenStore());
    expect(
      client.mediaUrl('/api/v1/media/1'),
      '${Uri.parse(expected).origin}/api/v1/media/1',
    );
    expect(kReceiveTimeout, greaterThanOrEqualTo(const Duration(seconds: 60)));
  });

  test(
    'timeouts keep cached data available without blaming the user’s internet',
    () {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final error = ApiException.fromDio(
          DioException(
            requestOptions: RequestOptions(path: '/auth/login'),
            type: type,
          ),
        );
        expect(error.isNetwork, isTrue);
        expect(error.isConnectionFailure, isFalse);
        for (final language in AppLanguage.values) {
          final strings = AppStrings.of(language);
          expect(strings.apiMessage(error), strings.requestTimedOut);
          expect(strings.sessionNotice(error.message), strings.requestTimedOut);
          expect(
            strings.apiMessage(error),
            isNot(strings.noConnectionTryAgain),
          );
        }
      }
      final offline = ApiException.fromDio(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(offline.isConnectionFailure, isTrue);
      expect(
        AppStrings.en.apiMessage(offline),
        AppStrings.en.noConnectionTryAgain,
      );
    },
  );

  test('an app upgrade ignores sessions from the former local API', () async {
    FlutterSecureStorage.setMockInitialValues({
      'unifix.access_token': 'old-local',
      'unifix.refresh_token': 'old-local-refresh',
    });
    final store = TokenStore();
    expect(await store.readTokens(), isNull);
    await store.writeTokens(accessToken: 'new', refreshToken: 'new-refresh');
    expect((await TokenStore().readTokens())?.accessToken, 'new');
    await store.clear();
    expect(await store.readTokens(), isNull);
  });
}
