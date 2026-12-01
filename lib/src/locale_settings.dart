import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The device's locale settings at one moment.
///
/// A value is null where the system has no answer.
@immutable
final class LocaleSettings {
  /// [region] is for a region known without a language. Left out, it is
  /// the [locale]'s.
  const LocaleSettings({
    this.locale,
    String? region,
    this.systemLanguage,
    this.decimalSeparator,
    this.groupingSeparator,
    this.groupSizes,
  }) : _region = region;

  /// The language the operating system gives the app, with the [region],
  /// like `en_DE`.
  final Locale? locale;

  /// The language the operating system gives the app, like `en`.
  ///
  /// The system chooses it from the user's languages and from what the app
  /// declares: the localizations of its bundle on iOS and macOS, its
  /// resources on Android. An app whose bundle declares only English gets
  /// `en` on a German iPhone, while Android gives the same app `de`. A
  /// language the user sets for the app alone comes first on both.
  ///
  /// It is not the language Flutter shows, which Flutter picks itself from
  /// the app's `supportedLocales`: ask `Localizations.localeOf` for that.
  String? get appLanguage => locale?.languageCode;

  /// The user's first language in the system settings, like `de`, whatever
  /// language the app is given.
  final String? systemLanguage;

  final String? _region;

  /// The user's region, like `DE`.
  ///
  /// On Android it is the region of the locale the app is given: Android
  /// keeps no region apart from its languages.
  String? get region => _region ?? locale?.countryCode;

  /// The decimal separator of the number format set in the system settings.
  ///
  /// It can't be derived from [locale]: the number format is a setting of
  /// its own. Android has no such setting, so there it is the separator of
  /// the locale the app is given.
  final String? decimalSeparator;

  /// The grouping separator of the number format set in the system
  /// settings. Empty where that format writes numbers ungrouped.
  final String? groupingSeparator;

  /// The sizes of the groups of digits the [groupingSeparator] divides,
  /// nearest the decimal separator first: `[3]` for 1,234,567, and `[3, 2]`
  /// for the Indian 12,34,567. The last size repeats, except a last 0,
  /// which puts all the digits left over in one group: `[3, 0]` writes
  /// 1234,567.
  ///
  /// Empty where the number format writes numbers ungrouped.
  final List<int>? groupSizes;

  @override
  bool operator ==(Object other) =>
      other is LocaleSettings &&
      other.locale == locale &&
      other.region == region &&
      other.systemLanguage == systemLanguage &&
      other.decimalSeparator == decimalSeparator &&
      other.groupingSeparator == groupingSeparator &&
      listEquals(other.groupSizes, groupSizes);

  @override
  int get hashCode => Object.hash(
    locale,
    region,
    systemLanguage,
    decimalSeparator,
    groupingSeparator,
    groupSizes == null ? null : Object.hashAll(groupSizes!),
  );

  @override
  String toString() =>
      'LocaleSettings($locale, region: $region, '
      'system language: $systemLanguage, '
      'decimal: $decimalSeparator, grouping: $groupingSeparator, '
      'groups: $groupSizes)';
}
