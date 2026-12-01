import 'dart:ui';

import 'package:cs_locale/src/locale_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('locale names are read in the Windows and POSIX spellings', () {
    expect(parseLocaleName('de-DE'), const Locale('de', 'DE'));
    expect(parseLocaleName('de_DE.UTF-8'), const Locale('de', 'DE'));
    expect(parseLocaleName('de_DE@euro'), const Locale('de', 'DE'));
    expect(parseLocaleName('de_DE.ISO-8859-15@euro'), const Locale('de', 'DE'));
    expect(parseLocaleName('EN_us'), const Locale('en', 'US'));
    expect(parseLocaleName('fil-PH'), const Locale('fil', 'PH'));
    expect(parseLocaleName('es-419'), const Locale('es', '419'));
    expect(parseLocaleName('es-ES_tradnl'), const Locale('es', 'ES'));
    expect(parseLocaleName('eo'), const Locale('eo'));
    expect(
      parseLocaleName('zh-Hans-CN'),
      const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hans',
        countryCode: 'CN',
      ),
    );
  });

  test('a script written as a POSIX modifier is kept', () {
    const serbianInLatin = Locale.fromSubtags(
      languageCode: 'sr',
      scriptCode: 'Latn',
      countryCode: 'RS',
    );
    expect(parseLocaleName('sr_RS@latin'), serbianInLatin);
    expect(parseLocaleName('sr_RS.UTF-8@latin'), serbianInLatin);
    expect(
      parseLocaleName('uz_UZ@cyrillic'),
      const Locale.fromSubtags(
        languageCode: 'uz',
        scriptCode: 'Cyrl',
        countryCode: 'UZ',
      ),
    );
    expect(
      parseLocaleName('tt_RU.UTF-8@iqtelif'),
      const Locale.fromSubtags(
        languageCode: 'tt',
        scriptCode: 'Latn',
        countryCode: 'RU',
      ),
    );
    expect(
      parseLocaleName('ks_IN@devanagari'),
      const Locale.fromSubtags(
        languageCode: 'ks',
        scriptCode: 'Deva',
        countryCode: 'IN',
      ),
    );
  });

  test('what follows the region is passed over', () {
    expect(parseLocaleName('ja-u-ca-japanese'), const Locale('ja'));
    expect(parseLocaleName('en-u-nu-latn'), const Locale('en'));
    expect(parseLocaleName('en-US-u-nu-latn'), const Locale('en', 'US'));
    expect(parseLocaleName('de-DE-1996'), const Locale('de', 'DE'));
    expect(parseLocaleName('de-1996'), const Locale('de'));
  });

  test('a language kept for private use is read alone', () {
    // A pseudo-locale of Windows.
    expect(parseLocaleName('qps-ploc'), const Locale('qps'));
    expect(parseLocaleName('qps-Latn-x-sh'), const Locale('qps'));
  });

  test('names that name no language are not locales', () {
    expect(parseLocaleName('C'), isNull);
    expect(parseLocaleName('POSIX'), isNull);
    expect(parseLocaleName('C.UTF-8'), isNull);
    expect(parseLocaleName(''), isNull);
    // An alias, which only the C library can look up.
    expect(parseLocaleName('german'), isNull);
  });

  test('the first name that names a language is taken', () {
    expect(firstLocale(['', 'C', ' de_DE ', 'en']), const Locale('de', 'DE'));
    expect(firstLocale(['C', '']), isNull);
    expect(firstLocale([]), isNull);
  });
}
