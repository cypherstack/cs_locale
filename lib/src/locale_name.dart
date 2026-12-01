import 'dart:ui';

final _language = RegExp(r'^[A-Za-z]{2,3}$');
final _script = RegExp(r'^[A-Za-z]{4}$');
final _region = RegExp(r'^(?:[A-Za-z]{2}|\d{3})$');

/// The scripts POSIX names write as a modifier, like `sr_RS@latin`.
const _scriptOfModifier = {
  'latin': 'Latn',
  'cyrillic': 'Cyrl',
  'devanagari': 'Deva',
  'iqtelif': 'Latn',
};

/// Languages in the range kept for private use, like the `qps` of
/// Windows' pseudo-locales. What follows them follows no standard.
final _privateLanguage = RegExp(r'^q[a-t][a-z]$');

/// Reads a locale name as Windows and Apple (`de-DE`, `zh-Hans-CN`) and
/// POSIX (`de_DE.UTF-8@euro`, `sr_RS@latin`) write them. Null when it names
/// no language, as with `C` and `POSIX`.
///
/// After the language come a script, if there is one, and then a region,
/// which is two letters or three digits. Anything after those is passed
/// over, like the settings a name carries behind `-u-`. Aliases like
/// `german` are not looked up.
Locale? parseLocaleName(String name) {
  final modifierAt = name.indexOf('@');
  final modifier = modifierAt < 0 ? null : name.substring(modifierAt + 1);
  final parts = name.split(RegExp('[.@]')).first.split(RegExp('[-_]'));
  if (!_language.hasMatch(parts.first)) {
    return null;
  }
  final language = parts.first.toLowerCase();
  if (_privateLanguage.hasMatch(language)) {
    return Locale(language);
  }

  var next = 1;
  String? script;
  if (next < parts.length && _script.hasMatch(parts[next])) {
    final part = parts[next++];
    script = part[0].toUpperCase() + part.substring(1).toLowerCase();
  }
  String? region;
  if (next < parts.length && _region.hasMatch(parts[next])) {
    region = parts[next].toUpperCase();
  }
  return Locale.fromSubtags(
    languageCode: language,
    scriptCode: script ?? _scriptOfModifier[modifier?.toLowerCase()],
    countryCode: region,
  );
}

/// The first of [names] that names a language.
Locale? firstLocale(Iterable<String> names) {
  for (final name in names) {
    final locale = parseLocaleName(name.trim());
    if (locale != null) {
      return locale;
    }
  }
  return null;
}

/// Null for an empty [value]: the systems write a missing part of a locale
/// as an empty string.
String? nonEmpty(String? value) =>
    value == null || value.isEmpty ? null : value;
