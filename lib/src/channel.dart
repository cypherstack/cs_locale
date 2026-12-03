import 'package:flutter/services.dart';

/// Connects to the plugin's native side, which every platform but Linux
/// has.
const channel = MethodChannel('cs_locale');

final _watchers = <void Function()>{};

/// Whether a handler is installed and the native side has been reset after a
/// Dart restart. Until then, buffered announcements are ignored.
bool _prepared = false;
Future<void>? _preparing;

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
  await _prepare();
  // Every watcher may have left while the startup reset was under way.
  if (_watchers.isEmpty) {
    return;
  }
  await channel.invokeMethod<void>('watch');
}

Future<void> _prepare() {
  if (_prepared) {
    return Future.value();
  }
  final underWay = _preparing;
  if (underWay != null) {
    return underWay;
  }
  late final Future<void> preparing;
  preparing = _reset().onError<Object>((error, stackTrace) {
    if (identical(_preparing, preparing)) {
      _preparing = null;
    }
    return Future.error(error, stackTrace);
  });
  return _preparing = preparing;
}

Future<void> _reset() async {
  channel.setMethodCallHandler((call) async {
    if (_prepared && call.method == 'changed') {
      for (final onChange in [..._watchers]) {
        onChange();
      }
    }
  });
  // A native plugin can survive a Dart hot restart. Stop its old watch before
  // accepting announcements for this isolate.
  await channel.invokeMethod<void>('unwatch');
  _prepared = true;
}

/// Ends [watch] for [onChange].
Future<void> unwatch(void Function() onChange) async {
  if (!_watchers.remove(onChange) || _watchers.isNotEmpty) {
    return;
  }
  _asked = null;
  await _prepare();
  await channel.invokeMethod<void>('unwatch');
}
