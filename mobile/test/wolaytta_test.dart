import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/api_exception.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/l10n/l10n.dart';
import 'package:unifix_mobile/core/l10n/wolaytta_localizations.dart';
import 'package:unifix_mobile/core/theme.dart';
import 'package:unifix_mobile/core/utils/formatters.dart';
import 'package:unifix_mobile/features/auth/register_screen.dart';
import 'package:unifix_mobile/features/technician/task_actions.dart';
import 'package:unifix_mobile/models/technician.dart';
import 'package:unifix_mobile/models/user.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';
import 'package:unifix_mobile/providers/report_providers.dart';

const wal = AppStrings.wal;

class _RegistrationApi extends ApiClient {
  _RegistrationApi() : super(tokenStore: TokenStore());
  String? submittedRole;

  @override
  Future<SignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
    required String universityCode,
    required String role,
    String? universityIdNumber,
    String? joinCode,
  }) async {
    submittedRole = role;
    if (joinCode != 'WSU123') {
      throw ApiException(
        statusCode: 403,
        code: 'invalid_join_code',
        message: 'Invalid join code',
      );
    }
    return const SignUpResult(
      approvalStatus: 'Pending',
      message: 'Your request is pending.',
    );
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Wolaytta sign-up switches language with errors and submits the correct role',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 1450));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _RegistrationApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWith((_) => api)],
          child: Consumer(
            builder: (context, ref, _) {
              return MaterialApp(
                locale: Locale(ref.watch(appLanguageProvider).code),
                supportedLocales: const [Locale('en'), Locale('wal')],
                localizationsDelegates: const [
                  ...wolayttaDelegates,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                theme: buildAppTheme(),
                home: const RegisterScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      Future<void> enter(String label, String value) async {
        await tester.enterText(
          find.widgetWithText(TextFormField, label).first,
          value,
        );
        await tester.pumpAndSettle();
      }

      await tap(AppStrings.en.signUpButton);
      expect(find.text(AppStrings.en.enterFullName), findsOneWidget);
      await tap('EN');
      await tap(AppLanguage.wal.nativeName);
      expect(await loadSavedAppLanguage(), AppLanguage.wal);
      final context = tester.element(find.byType(RegisterScreen));
      expect(Localizations.localeOf(context), const Locale('wal'));
      expect(MaterialLocalizations.of(context).backButtonTooltip, wal.back);
      expect(CupertinoLocalizations.of(context).cancelButtonLabel, wal.cancel);
      expect(find.text('Kumetta sunttaa'), findsOneWidget);
      expect(find.text('Ne kumetta sunttaa xaafa.'), findsOneWidget);
      expect(find.text(AppStrings.en.enterFullName), findsNothing);
      expect(find.text('Tamaariya'), findsOneWidget);
      await enter(wal.universityIdLabel, 'TEA-WSU-0007');
      expect(find.text(wal.studentIdFormat), findsOneWidget);
      await tap('Astamaariya');
      await enter(wal.universityIdLabel, 'UGR-WSU-0001');
      expect(find.text(wal.teacherIdFormat), findsOneWidget);
      await tap('Heeraa asaa');
      expect(find.text(wal.universityIdLabel), findsNothing);
      expect(find.text(wal.enterJoinCode), findsOneWidget);
      await enter(wal.fullNameLabel, 'Test Member');
      await enter(wal.emailLabel, 'test@example.com');
      await enter(wal.universityCodeLabel, 'WSU');
      await enter(wal.joinCodeLabel, 'WRONG');
      await enter(wal.passwordLabel, 'Passw0rd!');
      await tap(wal.signUpButton);
      expect(find.text(wal.invalidJoinCode), findsOneWidget);
      await enter(wal.joinCodeLabel, 'WSU123');
      await tap(wal.signUpButton);
      expect(api.submittedRole, 'CommunityWorker');
      expect(find.text(wal.signUpPendingTitle), findsOneWidget);
      expect(find.text(wal.signUpPendingBody), findsOneWidget);
      expect(find.text('Your request is pending.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'work log translates time and dates but preserves technician text',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appLanguageProvider.overrideWith(
              (_) => AppLanguageController(AppLanguage.wal),
            ),
            workUpdatesProvider.overrideWith(
              (_, id) async => [
                WorkUpdateItem.fromJson({
                  'type': 'Time',
                  'description': 'Original user note',
                  'minutesSpent': 25,
                  'createdAt': '2026-12-22T10:00:00',
                }),
              ],
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const Scaffold(body: TechnicianWorkLog(reportId: '1')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(wal.minutesLoggedEntry(25)), findsOneWidget);
      expect(find.text('Original user note'), findsOneWidget);
      expect(find.text('22/12/2026, 10:00'), findsOneWidget);
    },
  );

  test(
    'known server messages and labels use Wolaytta and preserve custom content',
    () {
      expect(wal.roleName('Student'), wal.roleStudent);
      expect(wal.roleName('CommunityWorker'), wal.roleCommunity);
      expect(wal.roleName('Technician'), isNot('Technician'));
      expect(
        wal.alertTitle('Your report was resolved'),
        wal.statusLabel('Resolved'),
      );
      expect(
        wal.alertTitle('Student verified fix (4/5)'),
        wal.studentVerifiedBadge(4),
      );
      expect(
        wal.alertBody('Your report was resolved', 'WSU-123: My title'),
        'WSU-123: My title',
      );
      expect(wal.categoryNameFor('Custom category'), 'Custom category');
      for (final name in [
        'Electrical',
        'Plumbing / Water',
        'IT and Equipment',
        'Cleaning and Hygiene',
        'Furniture and Doors',
        'Safety Hazard',
      ]) {
        expect(wal.categoryNameFor(name), isNot(name));
      }
      expect(
        wal.timelineNote('Submitted', 'Reported via QR at WSU-A12'),
        contains('WSU-A12'),
      );
      expect(
        wal.timelineNote(
          'Assigned',
          'Assigned to Test Name; priority Low → High: Original reason',
        ),
        allOf(
          contains('Test Name'),
          contains(wal.priorityLabel('High')),
          endsWith('Original reason'),
        ),
      );
      expect(wal.timelineNote('Reopened', 'Original note'), 'Original note');
      expect(
        wal.apiMessage(ApiException(message: 'Offline', isNetwork: true)),
        wal.noConnectionTryAgain,
      );
      expect(
        wal.apiMessage(
          ApiException(
            message: 'Bad input',
            statusCode: 422,
            fieldErrors: const {
              'universityCode': ['Unknown university code.'],
            },
          ),
        ),
        contains('yuuniversitiyaa'),
      );
      expect(
        dueLabel(DateTime(2026, 12, 22), isOverdue: true, l10n: wal),
        contains('22/12/2026'),
      );
    },
  );
}
