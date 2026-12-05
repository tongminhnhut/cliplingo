import 'package:cliplingo/l10n/gen/app_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:cliplingo/l10n/gen/app_localizations.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
