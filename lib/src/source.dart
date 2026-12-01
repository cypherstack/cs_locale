import 'dart:async';

import 'locale_settings.dart';

/// Where the settings come from.
final class Source {
  const Source(this.read, {this.announces = false});

  /// Asks for the settings as they are now.
  final FutureOr<LocaleSettings> Function() read;

  /// Whether the settings can change while the app runs, which the
  /// plugin's native side then announces.
  final bool announces;
}
