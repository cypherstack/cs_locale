import 'dart:async';
import 'dart:convert';

import 'package:cs_locale/cs_locale.dart';
import 'package:cs_locale/src/android.dart' as android;
import 'package:cs_locale/src/assemble.dart';
import 'package:cs_locale/src/channel.dart';
import 'package:cs_locale/src/follower.dart';
import 'package:cs_locale/src/source.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

const _german = {
  'languageCode': 'de',
  'scriptCode': '',
  'countryCode': 'DE',
  'systemLanguageCode': 'de',
  'decimalSeparator': ',',
  'groupingSeparator': '.',
  'groupSizes': [3],
};
const _american = {
  'languageCode': 'en',
  'scriptCode': '',
  'countryCode': 'US',
  'systemLanguageCode': 'en',
  'decimalSeparator': '.',
  'groupingSeparator': ',',
  'groupSizes': [3],
};
final _germanWithDots = {
  ..._german,
  'decimalSeparator': '.',
  'groupingSeparator': ',',
};
const _germanSettings = LocaleSettings(
  locale: Locale('de', 'DE'),
  systemLanguage: 'de',
  decimalSeparator: ',',
  groupingSeparator: '.',
  groupSizes: GroupSizes([3]),
);
const _americanSettings = LocaleSettings(
  locale: Locale('en', 'US'),
  systemLanguage: 'en',
  decimalSeparator: '.',
  groupingSeparator: ',',
  groupSizes: GroupSizes([3]),
);

/// A `CsLocale` whose settings the test chooses, replaced the way an app's
/// tests would: by a subclass.
class _LocaleOf extends CsLocale {
  _LocaleOf(this._follower);

  final SettingsFollower _follower;

  @override
  Future<LocaleSettings> current() => _follower.current();

  @override
  Stream<LocaleSettings> get settings => _follower.settings;
}

/// A `CsLocale` replaced by a mocking library.
class _MockLocale extends Mock implements CsLocale {}

class _UnchangedLocale extends CsLocale {}

/// An app's observer that cancels a subscription when the app returns.
class _CancelOnResume with WidgetsBindingObserver {
  _CancelOnResume(this.cancel);

  final void Function() cancel;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      cancel();
    }
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  /// What the Android side answers a read with.
  late Map<String, Object> system;

  /// The methods the native side was asked, in order.
  late List<String> asked;

  /// Follows the Android side, the one native side that answers on any
  /// system the tests run on.
  late SettingsFollower follower;

  /// Stands in for the Android side. [read] replaces its answer to a read,
  /// and [watch] runs when it is asked to watch.
  void useAndroid({Future<Object?> Function()? read, void Function()? watch}) {
    follower = SettingsFollower(const Source(android.read, announces: true));
    system = _german;
    asked = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      if (call.method == 'watch') {
        watch?.call();
      }
      if (call.method != 'read') {
        return null;
      }
      return read == null ? system : await read();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  /// The native side telling Dart that the system announced a change.
  Future<void> systemAnnounces() async {
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('changed')),
      (_) {},
    );
    await pumpEventQueue();
  }

  Future<void> appResumes() async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();
  }

  group('reading on Android', () {
    setUp(useAndroid);

    test('reports the locale, its parts and the separators', () async {
      final settings = await android.read();

      expect(settings, _germanSettings);
      expect(settings.appLanguage, 'de');
      expect(settings.systemLanguage, 'de');
      expect(settings.region, 'DE');
    });

    test('tells the app\'s language from the system\'s', () async {
      system = {..._german, 'languageCode': 'en'};

      final settings = await android.read();

      expect(settings.locale, const Locale('en', 'DE'));
      expect(settings.appLanguage, 'en');
      expect(settings.systemLanguage, 'de');
    });

    test('reports a script', () async {
      system = {..._german, 'languageCode': 'zh', 'scriptCode': 'Hans'};

      expect(
        (await android.read()).locale,
        const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hans',
          countryCode: 'DE',
        ),
      );
    });

    test('reports a language without a region', () async {
      system = {..._german, 'countryCode': ''};

      final settings = await android.read();

      expect(settings.locale, const Locale('de'));
      expect(settings.region, isNull);
    });

    test('has no locale without a language', () async {
      system = {..._german, 'languageCode': ''};

      final settings = await android.read();

      expect(settings.locale, isNull);
      expect(settings.appLanguage, isNull);
      expect(settings.region, 'DE');
      expect(settings.decimalSeparator, ',');
    });

    test('reports the group sizes', () async {
      system = {
        ..._german,
        'countryCode': 'IN',
        'groupSizes': [3, 2],
      };

      expect((await android.read()).groupSizes, [3, 2]);
    });

    test('reports no grouping separator where nothing is grouped', () async {
      system = {..._german, 'groupSizes': <int>[]};

      final settings = await android.read();

      expect(settings.groupSizes, isEmpty);
      expect(settings.groupingSeparator, '');
    });

    test('has no group sizes where Android gave none', () async {
      system = {..._german}..remove('groupSizes');

      final settings = await android.read();

      expect(settings.groupSizes, isNull);
      expect(settings.groupingSeparator, '.');
    });

    test('writes both languages by the same code', () async {
      // Java's retired code for Indonesian.
      system = {..._german, 'languageCode': 'in', 'systemLanguageCode': 'in'};

      final settings = await android.read();

      expect(settings.appLanguage, 'id');
      expect(settings.systemLanguage, 'id');
    });

    test('tells numbers written ungrouped from no answer', () async {
      system = {..._german, 'decimalSeparator': '', 'groupingSeparator': ''};

      final settings = await android.read();

      expect(settings.decimalSeparator, isNull);
      expect(settings.groupingSeparator, '');
    });

    test('a build without the plugin reports the failure', () {
      messenger.setMockMethodCallHandler(channel, null);

      expect(android.read(), throwsA(isA<MissingPluginException>()));
    });
  });

  group('the settings', () {
    late List<LocaleSettings> reported;
    late List<Object> errors;

    Future<StreamSubscription<LocaleSettings>> listen() async {
      final subscription = follower.settings.listen(
        reported.add,
        onError: errors.add,
      );
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      return subscription;
    }

    setUp(() {
      useAndroid();
      reported = [];
      errors = [];
    });

    test('start as they are', () async {
      await listen();

      expect(reported, [_germanSettings]);
      expect(errors, isEmpty);
    });

    test('are reported again when the system announces a change', () async {
      await listen();

      system = _american;
      await systemAnnounces();

      expect(reported, [_germanSettings, _americanSettings]);
    });

    test('are reported for a new number format alone', () async {
      await listen();

      system = _germanWithDots;
      await systemAnnounces();

      expect(reported, hasLength(2));
      expect(reported.last.locale, const Locale('de', 'DE'));
      expect(reported.last.decimalSeparator, '.');
      expect(reported.last.groupingSeparator, ',');
    });

    test('changed while the app was away are reported on its return', () async {
      await listen();

      system = _american;
      await appResumes();

      expect(reported, [_germanSettings, _americanSettings]);
    });

    test('are reported when Flutter reports new languages', () async {
      await listen();

      system = _american;
      binding.handleLocaleChanged();
      await pumpEventQueue();

      expect(reported, [_germanSettings, _americanSettings]);
    });

    test('are reported once each', () async {
      await listen();

      system = _american;
      await systemAnnounces();
      await appResumes();
      await systemAnnounces();
      system = _german;
      await appResumes();

      expect(reported, [_germanSettings, _americanSettings, _germanSettings]);
    });

    test('are not reported again when nothing changed', () async {
      await listen();

      await systemAnnounces();
      await appResumes();

      expect(reported, [_germanSettings]);
    });

    test('changed before listening are not missed', () async {
      expect(await android.read(), _germanSettings);
      system = _american;

      await listen();

      expect(reported, [_americanSettings]);
    });

    test('reach a second listener as they are when it joins', () async {
      await listen();
      system = _american;
      await systemAnnounces();

      final second = <LocaleSettings>[];
      final subscription = follower.settings.listen(second.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(second, [_americanSettings]);
      expect(reported, [_germanSettings, _americanSettings]);
    });

    test('reach every listener when they change', () async {
      await listen();
      final second = <LocaleSettings>[];
      final subscription = follower.settings.listen(second.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      system = _american;
      await systemAnnounces();

      expect(reported, [_germanSettings, _americanSettings]);
      expect(second, [_germanSettings, _americanSettings]);
    });

    test('reach a listener who left and came back as they are then', () async {
      final subscription = await listen();
      await subscription.cancel();
      system = _american;

      await listen();

      expect(reported, [_germanSettings, _americanSettings]);
    });

    test('come from one stream', () {
      expect(follower.settings, same(follower.settings));
    });

    test('are watched for by the native side before the first read', () async {
      await listen();

      expect(asked, ['watch', 'read']);
    });

    test('are watched for only while someone listens', () async {
      final first = await listen();
      final second = await listen();

      await first.cancel();
      expect(asked, isNot(contains('unwatch')));

      await second.cancel();
      await pumpEventQueue();
      expect(asked.last, 'unwatch');

      asked.clear();
      system = _american;
      await systemAnnounces();
      await appResumes();

      expect(asked, isEmpty);
      expect(reported, [_germanSettings, _germanSettings]);
    });

    test('are not watched for again when the last listener leaves while '
        'Flutter reports an event', () async {
      // Flutter calls its observers from a copy of their list, so the
      // follower's is still called after an earlier one cancelled.
      late StreamSubscription<LocaleSettings> subscription;
      final cancelling = _CancelOnResume(() => subscription.cancel());
      binding.addObserver(cancelling);
      addTearDown(() => binding.removeObserver(cancelling));
      subscription = follower.settings.listen(reported.add);
      await pumpEventQueue();

      await appResumes();

      expect(asked, ['watch', 'read', 'unwatch']);
    });

    test('of one value are reported for that value alone', () async {
      final languages = <String?>[];
      final separators = <String?>[];
      final locale = _LocaleOf(follower);
      final subscriptions = [
        locale
            .select((settings) => settings.systemLanguage)
            .listen(languages.add),
        locale
            .select((settings) => settings.decimalSeparator)
            .listen(separators.add),
      ];
      addTearDown(() => Future.wait(subscriptions.map((s) => s.cancel())));
      await pumpEventQueue();

      system = _germanWithDots;
      await systemAnnounces();
      system = {...system, 'systemLanguageCode': 'fr'};
      await systemAnnounces();
      system = {...system, 'languageCode': 'fr'};
      await systemAnnounces();

      expect(separators, [',', '.']);
      expect(languages, ['de', 'fr']);
    });

    test('of one list of values are reported when its values change', () async {
      final sizes = <List<int>?>[];
      final subscription = _LocaleOf(
        follower,
      ).select((settings) => settings.groupSizes?.toList()).listen(sizes.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // The function makes a new list each time, here with the same sizes.
      system = _germanWithDots;
      await systemAnnounces();
      system = {
        ..._german,
        'groupSizes': [3, 2],
      };
      await systemAnnounces();

      expect(sizes, [
        [3],
        [3, 2],
      ]);
    });

    test('can compare a collection nested in another value', () async {
      final values = <(String?, List<int>?)>[];
      final subscription = _LocaleOf(follower)
          .select(
            (settings) =>
                (settings.systemLanguage, settings.groupSizes?.toList()),
            equals: (previous, next) =>
                previous.$1 == next.$1 && listEquals(previous.$2, next.$2),
          )
          .listen(values.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      system = _germanWithDots;
      await systemAnnounces();
      system = {
        ..._german,
        'groupSizes': [3, 2],
      };
      await systemAnnounces();

      expect(values, hasLength(2));
      expect(values[0].$1, 'de');
      expect(values[0].$2, [3]);
      expect(values[1].$1, 'de');
      expect(values[1].$2, [3, 2]);
    });

    test('of the group sizes are reported when the sizes change', () async {
      final sizes = <GroupSizes?>[];
      final subscription = _LocaleOf(
        follower,
      ).select((settings) => settings.groupSizes).listen(sizes.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Each read brings new group sizes, here the same ones.
      system = _germanWithDots;
      await systemAnnounces();
      system = {
        ..._german,
        'groupSizes': [3, 2],
      };
      await systemAnnounces();

      expect(sizes, const [
        GroupSizes([3]),
        GroupSizes([3, 2]),
      ]);
    });

    test('of several values in a record are reported when one of them '
        'changes', () async {
      final pairs = <(String?, GroupSizes?)>[];
      final subscription = _LocaleOf(follower)
          .select((settings) => (settings.systemLanguage, settings.groupSizes))
          .listen(pairs.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Neither value changes here: the record's group sizes are new ones
      // with the same sizes.
      system = _germanWithDots;
      await systemAnnounces();
      system = {
        ..._german,
        'groupSizes': [3, 2],
      };
      await systemAnnounces();

      expect(pairs, const [
        ('de', GroupSizes([3])),
        ('de', GroupSizes([3, 2])),
      ]);
    });
  });

  group('a read', () {
    late List<LocaleSettings> reported;
    late List<Object> errors;

    void listen() {
      reported = [];
      errors = [];
      final subscription = follower.settings.listen(
        reported.add,
        onError: errors.add,
      );
      addTearDown(subscription.cancel);
    }

    test('that fails is reported, and the next one makes up for it', () async {
      var failing = true;
      useAndroid(
        read: () async =>
            failing ? throw PlatformException(code: 'unavailable') : system,
      );
      listen();
      await pumpEventQueue();

      expect(errors.single, isA<PlatformException>());
      expect(reported, isEmpty);

      failing = false;
      await systemAnnounces();

      expect(errors, hasLength(1));
      expect(reported, [_germanSettings]);
    });

    test('still under way when the last listener leaves is dropped', () async {
      final answer = Completer<Object?>();
      useAndroid(read: () => answer.future);
      reported = [];
      final subscription = follower.settings.listen(reported.add);
      await pumpEventQueue();

      await subscription.cancel();
      answer.complete(_german);
      await pumpEventQueue();

      expect(reported, isEmpty);
      expect(asked, ['watch', 'read', 'unwatch']);
    });

    test('under way is shared by the listeners that join meanwhile', () async {
      final answer = Completer<Object?>();
      var reads = 0;
      useAndroid(
        read: () {
          reads++;
          return answer.future;
        },
      );
      final reportedTo = [
        <LocaleSettings>[],
        <LocaleSettings>[],
        <LocaleSettings>[],
      ];
      for (final reported in reportedTo) {
        final subscription = follower.settings.listen(reported.add);
        addTearDown(subscription.cancel);
        await pumpEventQueue();
      }

      answer.complete(_german);
      await pumpEventQueue();

      expect(reads, 1);
      expect(reportedTo, everyElement([_germanSettings]));
    });

    test('overtaken by a later one is dropped', () async {
      final answers = [Completer<Object?>(), Completer<Object?>()];
      var reads = 0;
      useAndroid(read: () => answers[reads++].future);
      listen();
      await pumpEventQueue();
      await systemAnnounces();
      expect(reads, 2);

      // The later read answers first, with the newer settings.
      answers[1].complete(_american);
      await pumpEventQueue();
      answers[0].complete(_german);
      await pumpEventQueue();

      expect(reported, [_americanSettings]);
      expect(errors, isEmpty);
    });

    test('succeeds after a later overlapping read fails', () async {
      final answers = [Completer<Object?>(), Completer<Object?>()];
      var reads = 0;
      useAndroid(read: () => answers[reads++].future);
      listen();
      await pumpEventQueue();
      await systemAnnounces();
      expect(reads, 2);

      answers[1].completeError(PlatformException(code: 'unavailable'));
      await pumpEventQueue();
      answers[0].complete(_german);
      await pumpEventQueue();

      expect(errors.single, isA<PlatformException>());
      expect(reported, [_germanSettings]);
    });
  });

  group('a system that can\'t be followed', () {
    late List<LocaleSettings> reported;
    late List<Object> errors;
    var failing = true;

    void listen() {
      final subscription = follower.settings.listen(
        reported.add,
        onError: errors.add,
      );
      addTearDown(subscription.cancel);
    }

    setUp(() {
      failing = true;
      reported = [];
      errors = [];
      useAndroid(
        watch: () {
          if (failing) {
            throw PlatformException(code: 'unavailable');
          }
        },
      );
    });

    test('is reported, and still read', () async {
      listen();
      await pumpEventQueue();

      expect(errors.single, isA<PlatformException>());
      expect(reported, [_germanSettings]);
    });

    test('is reported to each listener that joins, once', () async {
      listen();
      await pumpEventQueue();
      final laterErrors = <Object>[];
      final later = follower.settings.listen((_) {}, onError: laterErrors.add);
      addTearDown(later.cancel);
      await pumpEventQueue();

      expect(laterErrors.single, isA<PlatformException>());
      expect(errors, hasLength(1));
    });

    test('is tried again when the next listener joins', () async {
      listen();
      await pumpEventQueue();
      expect(asked, ['watch', 'read']);

      failing = false;
      final laterErrors = <Object>[];
      final later = follower.settings.listen((_) {}, onError: laterErrors.add);
      addTearDown(later.cancel);
      await pumpEventQueue();
      expect(laterErrors, isEmpty);
      expect(asked.where((method) => method == 'watch'), hasLength(2));

      // Followed now, the first listener hears of a change too.
      system = _american;
      await systemAnnounces();
      expect(reported, [_germanSettings, _americanSettings]);
    });

    test('is tried again when the app returns', () async {
      listen();
      await pumpEventQueue();

      failing = false;
      system = _american;
      await appResumes();
      expect(asked.where((method) => method == 'watch'), hasLength(2));
      expect(reported, [_germanSettings, _americanSettings]);

      system = _german;
      await systemAnnounces();
      expect(reported.last, _germanSettings);
    });
  });

  group('CsLocale', () {
    test('can be replaced by a subclass', () async {
      useAndroid();
      final CsLocale locale = _LocaleOf(follower);

      expect(await locale.current(), _germanSettings);
      expect(await locale.settings.first, _germanSettings);
      // What it derives from the settings follows the subclass too.
      expect(await locale.select((settings) => settings.region).first, 'DE');
    });

    test('can be replaced by a mock', () async {
      String? anyValue(LocaleSettings settings) => null;
      registerFallbackValue(anyValue);
      final CsLocale locale = _MockLocale();
      when(locale.current).thenAnswer((_) async => _germanSettings);
      when(
        () => locale.settings,
      ).thenAnswer((_) => Stream.value(_germanSettings));
      // A mock inherits nothing, so what builds on the settings is set too.
      when(
        () => locale.select<String?>(any()),
      ).thenAnswer((_) => Stream.value(','));

      expect(await locale.current(), _germanSettings);
      expect(await locale.settings.toList(), [_germanSettings]);
      expect(
        await locale.select((settings) => settings.decimalSeparator).toList(),
        [','],
      );
    });

    test('gives every instance the one stream of the system', () {
      expect(_UnchangedLocale().settings, same(const CsLocale().settings));
    });
  });

  test('a source that announces nothing is only read', () async {
    // Nothing stands in for a native side here: asking one would fail.
    final reported = <LocaleSettings>[];
    final errors = <Object>[];
    final subscription = SettingsFollower(
      const Source(LocaleSettings.new),
    ).settings.listen(reported.add, onError: errors.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    expect(reported, [const LocaleSettings()]);
    expect(errors, isEmpty);
  });

  group('locale settings', () {
    test('take their region from the locale', () {
      const settings = LocaleSettings(locale: Locale('en', 'DE'));

      expect(settings.region, 'DE');
      expect(settings, const LocaleSettings(locale: Locale('en', 'DE')));
      expect(
        settings,
        const LocaleSettings(locale: Locale('en', 'DE'), region: 'DE'),
      );
    });

    test('can have a region without a language', () {
      const settings = LocaleSettings(region: 'DE');

      expect(settings.region, 'DE');
      expect(settings.locale, isNull);
      expect(settings.appLanguage, isNull);
      expect(settings, isNot(const LocaleSettings()));
    });

    test('normalize a retired region consistently', () {
      final settings = settingsOf(language: 'de', region: 'DD');

      expect(settings.locale, const Locale('de', 'DE'));
      expect(settings.region, 'DE');
    });

    test('differ by each value', () {
      expect(_germanSettings, isNot(_americanSettings));
      expect(
        _germanSettings,
        isNot(
          const LocaleSettings(
            locale: Locale('de', 'DE'),
            systemLanguage: 'de',
            decimalSeparator: ',',
            groupingSeparator: '',
          ),
        ),
      );
      expect(_germanSettings.hashCode, isNot(_americanSettings.hashCode));
      expect(
        _germanSettings,
        isNot(
          const LocaleSettings(
            locale: Locale('de', 'DE'),
            systemLanguage: 'de',
            decimalSeparator: ',',
            groupingSeparator: '.',
            groupSizes: GroupSizes([3, 2]),
          ),
        ),
      );
    });

    test('compare their group sizes by value', () {
      final settings = LocaleSettings(groupSizes: GroupSizes([3, 2].toList()));

      expect(settings, const LocaleSettings(groupSizes: GroupSizes([3, 2])));
      expect(
        settings.hashCode,
        const LocaleSettings(groupSizes: GroupSizes([3, 2])).hashCode,
      );
      expect(settings, isNot(const LocaleSettings()));
      expect(
        settings,
        isNot(const LocaleSettings(groupSizes: GroupSizes([3]))),
      );
    });
  });

  group('group sizes', () {
    test('are kept in their shortest form', () {
      expect(shortestGroupSizes([3]), [3]);
      expect(shortestGroupSizes([3, 3, 3]), [3]);
      expect(shortestGroupSizes([3, 2, 2]), [3, 2]);
      expect(shortestGroupSizes([3, 0, 2]), [3, 0]);
      expect(shortestGroupSizes([3, 0, 0]), [3, 0]);
      expect(shortestGroupSizes([0, 3]), isEmpty);
      expect(shortestGroupSizes([-1]), isEmpty);
      expect(shortestGroupSizes([]), isEmpty);
    });

    test('can\'t be changed once read', () {
      expect(() => shortestGroupSizes([3, 2]).add(2), throwsUnsupportedError);
    });

    test('are equal when their sizes are', () {
      final sizes = GroupSizes([3, 2].toList());

      // Asked with ==, as `expect` would also take two lists for equal.
      expect(sizes == const GroupSizes([3, 2]), isTrue);
      expect(sizes.hashCode, const GroupSizes([3, 2]).hashCode);
      expect(sizes == const GroupSizes([3]), isFalse);
      expect(sizes == const GroupSizes([2, 3]), isFalse);
      expect(sizes == const GroupSizes([3, 2, 2]), isFalse);
      expect((',', sizes) == (',', const GroupSizes([3, 2])), isTrue);
      expect({sizes}.contains(const GroupSizes([3, 2])), isTrue);
    });

    test('are read as a list is', () {
      const sizes = GroupSizes([3, 2]);

      expect(sizes[0], 3);
      expect(sizes[1], 2);
      expect(sizes.length, 2);
      expect([for (final size in sizes) size], [3, 2]);
      expect('$sizes', '[3, 2]');
      expect(const GroupSizes([]), isEmpty);
      expect('${const GroupSizes([])}', '[]');
    });

    test('are encoded as a JSON list', () {
      expect(jsonEncode(const GroupSizes([3, 2])), '[3,2]');
    });

    test('of the settings are in their shortest form', () {
      expect(
        settingsOf(groupSizes: [3, 2, 2]).groupSizes ==
            const GroupSizes([3, 2]),
        isTrue,
      );
      expect(settingsOf(groupSizes: [0]).groupSizes, isEmpty);
      expect(settingsOf().groupSizes, isNull);
    });

    test('are read from ICU\'s two sizes', () {
      expect(icuGroupSizes(grouped: true, primary: 3, secondary: 0), [3]);
      expect(icuGroupSizes(grouped: true, primary: 3, secondary: -1), [3]);
      expect(icuGroupSizes(grouped: true, primary: 3, secondary: 3), [3]);
      expect(icuGroupSizes(grouped: true, primary: 3, secondary: 2), [3, 2]);
      expect(icuGroupSizes(primary: 3, secondary: 2), [3, 2]);
      expect(icuGroupSizes(grouped: false, primary: 3), isEmpty);
      expect(icuGroupSizes(grouped: true, primary: 0), isEmpty);
      expect(icuGroupSizes(grouped: true), isNull);
    });

    test('that group nothing empty the grouping separator', () {
      expect(
        settingsOf(groupingSeparator: ',', groupSizes: []).groupingSeparator,
        '',
      );
      expect(
        settingsOf(groupingSeparator: ',', groupSizes: [3]).groupingSeparator,
        ',',
      );
      expect(settingsOf(groupingSeparator: ',').groupingSeparator, ',');
    });
  });

  group('the native side', () {
    setUp(useAndroid);

    test('clears announcements buffered before its first watch', () async {
      binding.channelBuffers.push(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('changed')),
        (_) {},
      );
      await pumpEventQueue();
      var announced = 0;
      void onChange() => announced++;
      addTearDown(() => unwatch(onChange));

      await watch(onChange);
      await pumpEventQueue();

      expect(announced, 0);
      // The full suite may already have prepared the process; this test on its
      // own observes the startup reset too.
      expect(asked, anyOf(equals(['watch']), equals(['unwatch', 'watch'])));
    });

    test('passes its announcement on until stopped', () async {
      var announced = 0;
      void onChange() => announced++;

      final watching = watch(onChange);
      addTearDown(() => unwatch(onChange));
      await watching;
      await systemAnnounces();
      await unwatch(onChange);
      await systemAnnounces();

      expect(announced, 1);
      expect(asked, ['watch', 'unwatch']);
    });

    test('does not replay an announcement made while stopped', () async {
      var announced = 0;
      void onChange() => announced++;
      addTearDown(() => unwatch(onChange));

      await watch(onChange);
      await systemAnnounces();
      await unwatch(onChange);
      binding.channelBuffers.push(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('changed')),
        (_) {},
      );
      await pumpEventQueue();
      await watch(onChange);
      await pumpEventQueue();

      expect(announced, 1);
    });

    test('watches from the first to join until the last leaves', () async {
      var first = 0;
      var second = 0;
      void onFirst() => first++;
      void onSecond() => second++;

      final watchingFirst = watch(onFirst);
      addTearDown(() => unwatch(onFirst));
      await watchingFirst;
      final watchingSecond = watch(onSecond);
      addTearDown(() => unwatch(onSecond));
      await watchingSecond;
      await systemAnnounces();
      await unwatch(onSecond);
      await systemAnnounces();
      expect(asked, ['watch']);

      await unwatch(onFirst);
      await systemAnnounces();

      expect(first, 2);
      expect(second, 1);
      expect(asked, ['watch', 'unwatch']);
    });

    test('is not asked again after an earlier ask fails late', () async {
      final answers = <Completer<Object?>>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call.method);
        if (call.method != 'watch') {
          return null;
        }
        final answer = Completer<Object?>();
        answers.add(answer);
        return answer.future;
      });
      void onFirst() {}
      void onSecond() {}

      // The first ask is still unanswered when its watcher leaves and joins
      // again, which asks a second time.
      final first = watch(onFirst);
      addTearDown(() => unwatch(onFirst));
      await pumpEventQueue();
      await unwatch(onFirst);
      final second = watch(onFirst);
      await pumpEventQueue();
      answers[0].completeError(PlatformException(code: 'unavailable'));
      answers[1].complete(null);
      await expectLater(first, throwsA(isA<PlatformException>()));
      await second;

      final third = watch(onSecond);
      addTearDown(() => unwatch(onSecond));
      await pumpEventQueue();
      expect(asked, ['watch', 'unwatch', 'watch']);

      await third;
      await unwatch(onFirst);
      await unwatch(onSecond);
    });

    test('keeps announcing to one follower when another leaves', () async {
      final reported = <LocaleSettings>[];
      final staying = follower.settings.listen(reported.add);
      addTearDown(staying.cancel);
      await pumpEventQueue();

      final other = SettingsFollower(
        const Source(android.read, announces: true),
      );
      await other.settings.first;
      await pumpEventQueue();

      system = _american;
      await systemAnnounces();

      expect(reported, [_germanSettings, _americanSettings]);
    });
  });
}
