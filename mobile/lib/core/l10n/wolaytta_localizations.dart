import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_language.dart';
import 'app_strings.dart';

/// Flutter has no built-in wal delegate. Keep the app locale intact while
/// providing the system controls used in the forms and navigation.
const wolayttaDelegates = <LocalizationsDelegate<dynamic>>[
  _WalDelegate<MaterialLocalizations>(_Material()),
  _WalDelegate<CupertinoLocalizations>(_Cupertino()),
];

class _WalDelegate<T> extends LocalizationsDelegate<T> {
  const _WalDelegate(this.labels);
  final T labels;
  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == AppLanguage.wal.code;
  @override
  Future<T> load(Locale locale) => SynchronousFuture<T>(labels);
  @override
  bool shouldReload(_WalDelegate<T> old) => false;
}

mixin _Editing {
  String get copyButtonLabel => 'Woraqaara ekka';
  String get cutButtonLabel => 'Qanxxa';
  String get pasteButtonLabel => 'Gatta';
  String get selectAllButtonLabel => 'Ubbaa doora';
  String get cancelButtonLabel => AppStrings.wal.cancel;
}

class _Material extends DefaultMaterialLocalizations with _Editing {
  const _Material();
  @override
  String get backButtonTooltip => AppStrings.wal.back;
  @override
  String get closeButtonLabel => 'Gordda';
  @override
  String get modalBarrierDismissLabel => closeButtonLabel;
  @override
  String get showMenuTooltip => 'Doorota bessa';
  @override
  String get refreshIndicatorSemanticLabel => AppStrings.wal.refresh;
  @override
  String get okButtonLabel => 'Ee';
  @override
  String get moreButtonTooltip => 'Gujo';
}

class _Cupertino extends DefaultCupertinoLocalizations with _Editing {
  const _Cupertino();
  @override
  String get backButtonLabel => AppStrings.wal.back;
  @override
  String get clearButtonLabel => 'Qucca';
}
