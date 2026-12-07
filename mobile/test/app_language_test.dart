import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:unifix_mobile/core/l10n/l10n.dart';
import 'package:unifix_mobile/widgets/language_selector.dart';

void main() {
  test('mobile ships English, Amharic, and Wolita', () {
    expect(
      AppLanguage.values.map((AppLanguage lang) => lang.code),
      containsAll(<String>['en', 'am', 'wal']),
    );
    expect(AppLanguage.fromCode('am'), AppLanguage.am);
    expect(AppLanguage.fromCode('wal'), AppLanguage.wal);
    expect(AppLanguage.fromCode('unknown'), AppLanguage.en);

    expect(AppLanguage.am.nativeName, 'አማርኛ');
    expect(AppLanguage.wal.nativeName, isNotEmpty);
  });

  test('Amharic and Wolita include translated student copy', () {
    expect(AppStrings.am.signInTitle, contains('UniFix'));
    expect(AppStrings.am.signInTitle, isNot(AppStrings.en.signInTitle));
    expect(AppStrings.wal.signInTitle, isNot(AppStrings.en.signInTitle));
    expect(
      AppStrings.am.reportProblemTitle,
      isNot(AppStrings.en.reportProblemTitle),
    );
    expect(
      AppStrings.wal.reportProblemTitle,
      isNot(AppStrings.en.reportProblemTitle),
    );
    expect(AppStrings.am.noAlertsTitle, isNot(AppStrings.en.noAlertsTitle));
    expect(AppStrings.wal.noAlertsTitle, isNot(AppStrings.en.noAlertsTitle));
  });

  test('saved language is restored and new selections are persisted', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      appLanguageStorageKey: 'wal',
    });

    expect(await loadSavedAppLanguage(), AppLanguage.wal);

    final AppLanguageController controller = AppLanguageController(
      AppLanguage.en,
    );
    await controller.setLanguage(AppLanguage.am);

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(appLanguageStorageKey), 'am');
    expect(controller.state, AppLanguage.am);
  });

  testWidgets('language selector rebuilds visible copy in Amharic and Wolita', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  const LanguageSelector(compact: true),
                  Consumer(
                    builder: (BuildContext context, WidgetRef ref, _) {
                      final AppStrings l10n = ref.watch(stringsProvider);
                      return Text(l10n.signInTitle);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.en.signInTitle), findsOneWidget);

    await tester.tap(find.text(AppLanguage.am.nativeName));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.am.signInTitle), findsOneWidget);
    expect(find.text(AppStrings.en.signInTitle), findsNothing);

    await tester.tap(find.text(AppLanguage.wal.nativeName));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.wal.signInTitle), findsOneWidget);
    expect(find.text(AppStrings.am.signInTitle), findsNothing);
  });
}
