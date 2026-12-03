import 'dart:async';

import 'package:flutter/widgets.dart';

import 'channel.dart' as channel;
import 'locale_settings.dart';
import 'source.dart';

typedef _Failure = ({Object error, StackTrace stackTrace});

/// Reads the settings from a [Source] and reports them to its listeners: as
/// they are when one starts to listen, then again each time they change.
final class SettingsFollower {
  SettingsFollower(this._source);

  final Source _source;

  /// The settings as they are now.
  Future<LocaleSettings> current() async => _source.read();

  /// The settings as they are when listening starts, then again each time
  /// one of them changes.
  late final Stream<LocaleSettings> settings = Stream.multi(
    _join,
    isBroadcast: true,
  );

  final _listeners = <MultiStreamController<LocaleSettings>>{};

  /// The listeners still waiting for the settings they start with.
  final _unseeded = <MultiStreamController<LocaleSettings>>{};

  late final _flutterObserver = _FlutterObserver(_refresh);
  LocaleSettings? _known;
  WidgetsBinding? _observed;

  /// Whether the native side was asked to announce changes.
  bool _watching = false;

  /// Whether the system is followed: Flutter is observed and the native
  /// side announces.
  bool _following = false;

  /// The attempt to follow the system that is under way.
  Future<_Failure?>? _starting;

  /// How often the last listener has left.
  int _sessions = 0;

  /// How many reads were started, and which of them is still under way.
  int _reads = 0;
  int _applied = 0;
  int? _reading;

  Future<void> _join(MultiStreamController<LocaleSettings> listener) async {
    _listeners.add(listener);
    _unseeded.add(listener);
    listener.onCancel = () => _leave(listener);
    // The settings are read once the system is followed, so that no change
    // falls between the two. Every listener tries, as what stood in the way
    // of an earlier one may be gone.
    final failure = await _follow();
    if (!_listeners.contains(listener)) {
      return;
    }
    if (failure != null) {
      listener.addError(failure.error, failure.stackTrace);
    }
    // A read under way brings this listener its settings too.
    if (_reading != _reads) {
      _check();
    }
  }

  void _leave(MultiStreamController<LocaleSettings> listener) {
    _listeners.remove(listener);
    _unseeded.remove(listener);
    if (_listeners.isEmpty) {
      _unfollow();
    }
  }

  /// Follows the system, unless it is followed already or announces
  /// nothing. Completes with what stood in the way, if anything did.
  Future<_Failure?> _follow() {
    if (!_source.announces || _following) {
      return Future.value();
    }
    final underWay = _starting;
    if (underWay != null) {
      return underWay;
    }
    final start = _start();
    _starting = start;
    start.whenComplete(() {
      if (identical(_starting, start)) {
        _starting = null;
      }
    });
    return start;
  }

  Future<_Failure?> _start() async {
    final session = _sessions;
    try {
      if (_observed == null) {
        final binding = _binding();
        binding.addObserver(_flutterObserver);
        _observed = binding;
      }
      _watching = true;
      await channel.watch(_refresh);
    } catch (error, stackTrace) {
      return (error: error, stackTrace: stackTrace);
    }
    // The last listener may have left in the meantime.
    if (session == _sessions) {
      _following = true;
    }
    return null;
  }

  void _unfollow() {
    _sessions++;
    // What a read under way brings back is no longer wanted. Mark this
    // boundary as applied so that an older read cannot cross it.
    _applied = ++_reads;
    _known = null;
    _following = false;
    _starting = null;
    _observed?.removeObserver(_flutterObserver);
    _observed = null;
    if (_watching) {
      _watching = false;
      // Nobody is left to tell of a failure, and the same one was reported
      // when watching began.
      channel.unwatch(_refresh).catchError((Object _) {});
    }
  }

  /// The binding the app made. Making one here would take that choice from
  /// an app with a binding of its own.
  WidgetsBinding _binding() {
    try {
      return WidgetsBinding.instance;
    } on Error {
      throw StateError(
        'The locale settings were listened to before the app had a binding. '
        'Listen after runApp() or WidgetsFlutterBinding.ensureInitialized(), '
        'on the main isolate.',
      );
    }
  }

  /// Reads again after something that may have changed the settings.
  Future<void> _refresh() async {
    // Flutter calls its observers from a copy of their list, so this can
    // come after the last listener left. Following again then would leave
    // the system followed for nobody.
    if (_listeners.isEmpty) {
      return;
    }
    // A system that couldn't be followed fully is tried again first. What
    // stood in the way was reported when a listener joined.
    await _follow();
    await _check();
  }

  Future<void> _check() async {
    if (_listeners.isEmpty) {
      return;
    }
    final read = ++_reads;
    _reading = read;
    final LocaleSettings settings;
    try {
      settings = await _source.read();
    } catch (error, stackTrace) {
      if (read == _reads) {
        _report(error, stackTrace);
      }
      return;
    } finally {
      if (_reading == read) {
        _reading = null;
      }
    }
    // Reads can overlap. Keep the newest successful answer seen so far: a
    // later failure does not make an earlier successful answer worthless.
    if (read <= _applied) {
      return;
    }
    _applied = read;
    final changed = settings != _known;
    _known = settings;
    for (final listener in [...changed ? _listeners : _unseeded]) {
      listener.add(settings);
    }
    _unseeded.clear();
  }

  void _report(Object error, StackTrace stackTrace) {
    for (final listener in [..._listeners]) {
      listener.addError(error, stackTrace);
    }
  }
}

/// Follows what Flutter itself reports. Neither event replaces the system's
/// notification. Flutter stays silent about a new number format, reports
/// new languages on Windows and Linux only at startup, and a return to the
/// foreground comes too late for an app that never left it.
class _FlutterObserver with WidgetsBindingObserver {
  _FlutterObserver(this.refresh);

  final void Function() refresh;

  @override
  void didChangeLocales(List<Locale>? locales) => refresh();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    }
  }
}
