import 'package:flutter/widgets.dart';

extension L10n on BuildContext {
  bool get isKorean => Localizations.localeOf(this).languageCode == 'ko';

  /// The English or Korean string for the current locale.
  String tr(String en, String ko) => isKorean ? ko : en;
}
