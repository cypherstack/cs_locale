import 'package:flutter/services.dart';

/// Connects to the plugin's native side, which every platform but Linux
/// has.
const channel = MethodChannel('cs_locale');

final _watchers = <void Function()>{};

/// The native side being asked to watch, while there are watchers.
Future<void>? _asked;

/// Has the native side call [onChange] each time the system announces a
/// change, until [unwatch] is called with the same function.
///
/// The native side watches from the first function that joins until the
/// last one leaves, and says nothing otherwise, so nothing piles up while
/// nobody listens.
Future<void> watch(void Function() onChange) {
  _watchers.add(onChange);
  final asked = _asked;
  if (asked != null) {
    return asked;
  }
  late final Future<void> asking;
  asking = _ask().onError<Object>((error, stackTrace) {
    // The next to join asks again, unless the native side was asked again
    // already: the watchers can leave and join while an ask goes unanswered.
    if (identical(_asked, asking)) {
      _asked = null;
    }
    return Future.error(error, stackTrace);
  });
  return _asked = asking;
}

Future<void> _ask() async {
  channel.setMethodCallHandler((call) async {
    if (call.method == 'changed') {
      for (final onChange in [..._watchers]) {
        onChange();
      }
    }
  });
  await channel.invokeMethod<void>('watch');
}

/// Ends [watch] for [onChange].
Future<void> unwatch(void Function() onChange) async {
  if (!_watchers.remove(onChange) || _watchers.isNotEmpty) {
    return;
  }
  _asked = null;
  channel.setMethodCallHandler(null);
  await channel.invokeMethod<void>('unwatch');
}
