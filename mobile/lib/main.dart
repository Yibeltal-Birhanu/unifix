import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppLanguage initialLanguage = await loadSavedAppLanguage();
  runApp(
    ProviderScope(
      overrides: <Override>[
        appLanguageProvider.overrideWith(
          (_) => AppLanguageController(initialLanguage),
        ),
      ],
      child: const UniFixApp(),
    ),
  );
}
