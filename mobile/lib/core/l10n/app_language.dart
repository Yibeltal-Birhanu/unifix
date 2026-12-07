import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';

const String appLanguageStorageKey = 'unifix_app_language';

enum AppLanguage {
  en(code: 'en', nativeName: 'English', shortLabel: 'EN'),
  am(code: 'am', nativeName: 'አማርኛ', shortLabel: 'አማ'),
  wal(code: 'wal', nativeName: 'Wolayttattuwa', shortLabel: 'WAL');

  const AppLanguage({
    required this.code,
    required this.nativeName,
    required this.shortLabel,
  });

  final String code;
  final String nativeName;
  final String shortLabel;

  static AppLanguage fromCode(String? code) {
    final String normalized = (code ?? '').trim().toLowerCase();
    for (final AppLanguage language in AppLanguage.values) {
      if (language.code == normalized) return language;
    }
    return AppLanguage.en;
  }
}

Future<AppLanguage> loadSavedAppLanguage() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return AppLanguage.fromCode(prefs.getString(appLanguageStorageKey));
  } catch (_) {
    return AppLanguage.en;
  }
}

class AppLanguageController extends StateNotifier<AppLanguage> {
  AppLanguageController([AppLanguage initial = AppLanguage.en])
      : super(initial) {
    if (initial == AppLanguage.en) {
      _restoreIfStored();
    }
  }

  bool _manualOverride = false;

  Future<void> _restoreIfStored() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(appLanguageStorageKey);
      if (!_manualOverride && saved != null && mounted) {
        final AppLanguage parsed = AppLanguage.fromCode(saved);
        if (parsed != state) {
          state = parsed;
        }
      }
    } catch (_) {
      // Ignore storage errors (e.g. in isolated widget tests without prefs).
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    _manualOverride = true;
    state = language;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(appLanguageStorageKey, language.code);
    } catch (_) {
      // Ignore storage errors so UI selection still takes effect in memory.
    }
  }
}

final StateNotifierProvider<AppLanguageController, AppLanguage>
    appLanguageProvider =
    StateNotifierProvider<AppLanguageController, AppLanguage>(
  (Ref ref) => AppLanguageController(),
);

final Provider<AppStrings> stringsProvider = Provider<AppStrings>(
  (Ref ref) => AppStrings.of(ref.watch(appLanguageProvider)),
);

/// Watches [stringsProvider] when inside a [ProviderScope] and safely falls
/// back to [AppStrings.en] when mounted standalone (such as in isolated
/// component tests).
class L10nConsumer extends StatelessWidget {
  const L10nConsumer({super.key, required this.builder});

  final Widget Function(BuildContext context, AppStrings l10n) builder;

  @override
  Widget build(BuildContext context) {
    if (context
            .getElementForInheritedWidgetOfExactType<UncontrolledProviderScope>() !=
        null) {
      return Consumer(
        builder: (BuildContext context, WidgetRef ref, _) {
          return builder(context, ref.watch(stringsProvider));
        },
      );
    }
    return builder(context, AppStrings.en);
  }
}
