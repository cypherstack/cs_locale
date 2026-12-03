import 'dart:ui';

import 'package:cs_locale/cs_locale.dart';
import 'package:cs_locale/src/channel.dart';
import 'package:cs_locale/src/follower.dart';
import 'package:cs_locale/src/source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _german = LocaleSettings(
  locale: Locale('de', 'DE'),
  decimalSeparator: ',',
  groupingSeparator: '.',
);
const _american = LocaleSettings(
  locale: Locale('en', 'US'),
  decimalSeparator: '.',
  groupingSeparator: ',',
);

// This file makes no binding before its test listens, as an app does that
// listens ahead of runApp.
void main() {
  test('listening before the app has a binding is reported, and made up for '
      'by the next listener', () async {
    var system = _german;
    final follower = SettingsFollower(Source(() => system, announces: true));

    final early = <LocaleSettings>[];
    final earlyErrors = <Object>[];
    final first = follower.settings.listen(early.add, onError: earlyErrors.add);
    addTearDown(first.cancel);
    await pumpEventQueue();

    expect(earlyErrors.single, isA<StateError>());
    expect(early, [_german]);

    // The app makes its binding, and something else listens.
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final late = <LocaleSettings>[];
    final lateErrors = <Object>[];
    final second = follower.settings.listen(late.add, onError: lateErrors.add);
    addTearDown(second.cancel);
    await pumpEventQueue();

    expect(lateErrors, isEmpty);
    expect(late, [_german]);
    expect(asked, ['unwatch', 'watch']);

    // The system is followed now, for the early listener too.
    system = _american;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('changed')),
      (_) {},
    );
    await pumpEventQueue();

    expect(early, [_german, _american]);
    expect(late, [_german, _american]);
    expect(earlyErrors, hasLength(1));
  });
}
