import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'generated/xboard_localizations.dart';

export 'generated/xboard_localizations.dart';

final _localizations = <String, XBoardLocalizations>{};

XBoardLocalizations xboardStringsForLocale(String locale) {
  return _localizations.putIfAbsent(locale, () {
    final parts = locale.replaceAll('-', '_').split('_');
    final language = parts.first;
    if (!XBoardLocalizations.supportedLocales.any(
      (supported) => supported.languageCode == language,
    )) {
      return lookupXBoardLocalizations(const Locale('en'));
    }
    final country = parts.length > 1 ? parts[1] : null;
    return lookupXBoardLocalizations(Locale(language, country));
  });
}

XBoardLocalizations get xboardL10n =>
    xboardStringsForLocale(Intl.getCurrentLocale());
