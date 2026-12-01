import 'locale_settings.dart';
import 'source.dart';

/// Stands in for `system.dart` where there is no `dart:io` or `dart:ffi`,
/// as on the web, so that an app using the package still compiles there.
/// Nothing is read: every value is null.
Source systemSource() => const Source(LocaleSettings.new);
