import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;

import 'src/follower.dart';
import 'src/locale_settings.dart';
import 'src/no_system.dart' if (dart.library.io) 'src/system.dart';

export 'src/group_sizes.dart';
export 'src/locale_settings.dart';

/// Reads the device's locale settings from the operating system and tells
/// when they change.
///
/// Every instance reads the same system, so one is as good as another. It
/// is a plain class: code that is handed a `CsLocale` can be handed a
/// subclass or a mock of it in tests.
class CsLocale {
  const CsLocale();

  static final _system = SettingsFollower(systemSource());

  /// The settings as they are now.
  ///
  /// On Android this throws where the plugin's native side can't be
  /// reached, as in a build without it. The other platforms read without it.
  Future<LocaleSettings> current() => _system.current();

  /// The settings as they are when listening starts, then again each time
  /// the app's language, the system's language, the region or the number
  /// format changes.
  ///
  /// Starting with the settings as they are leaves no gap for a change to
  /// fall into, as there is between asking [current] and listening.
  ///
  /// The system's own notification is followed, so a change is reported
  /// while the app stays in the foreground, as when the settings sit beside
  /// it on a tablet or a folding phone. As a safety net the settings are
  /// also read again when the app returns to the foreground and, on iOS,
  /// macOS and Android, when Flutter reports new languages. On Linux they
  /// come from the environment, which is fixed at launch, so nothing is
  /// followed there.
  ///
  /// A read that fails arrives as an error, as does a system that can't be
  /// followed, so pass `onError` when listening. Listen on the app's main
  /// isolate, once its binding exists: after `runApp` or
  /// `WidgetsFlutterBinding.ensureInitialized()`. Following the system is
  /// tried again when the next listener joins.
  Stream<LocaleSettings> get settings => _system.settings;

  /// One [value] of the [settings]: as it is when listening starts, then
  /// again each time it changes. To follow several of them at once, return
  /// a record. A list the function makes changes when its values do. Pass
  /// [equals] when the selected value contains a list, set, map, or another
  /// value whose `==` does not compare its contents.
  ///
  /// ```dart
  /// locale.select((settings) => settings.decimalSeparator);
  /// locale.select(
  ///   (settings) => (settings.groupingSeparator, settings.groupSizes),
  /// );
  /// ```
  ///
  /// Each call makes a new stream, so keep the stream rather than calling
  /// this while building a widget.
  Stream<T> select<T>(
    T Function(LocaleSettings settings) value, {
    bool Function(T previous, T next)? equals,
  }) => settings.map(value).distinct(equals ?? _same);
}

/// A function that makes a list makes a new one on each call, so lists are
/// compared by their values.
bool _same(Object? previous, Object? next) => previous is List && next is List
    ? listEquals(previous, next)
    : previous == next;
