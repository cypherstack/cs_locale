import 'dart:io';

import 'android.dart' as android;
import 'apple.dart' as apple;
import 'linux.dart' as linux;
import 'locale_settings.dart';
import 'source.dart';
import 'windows.dart' as windows;

/// The settings of the operating system the app runs on.
///
/// The system itself says which it is, not Flutter's
/// `defaultTargetPlatform`, which tests and apps override: the sources call
/// into the system's own libraries, and another system's would answer
/// wrongly or not at all.
Source systemSource() {
  return switch (Platform.operatingSystem) {
    'ios' || 'macos' => const Source(apple.read, announces: true),
    'android' => const Source(android.read, announces: true),
    'windows' => const Source(windows.read, announces: true),
    // The environment is fixed at launch, so nothing can change.
    'linux' => Source(() => linux.read(Platform.environment)),
    _ => const Source(LocaleSettings.new),
  };
}
