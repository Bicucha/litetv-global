import 'package:flauncher/lite_tv/sections/store_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catalog ships the streaming apps people expect', () {
    final packages = storeCatalog.map((app) => app.package).toSet();

    expect(
      packages,
      containsAll(<String>[
        'com.netflix.ninja',
        'com.google.android.youtube.tv',
        'com.spotify.tv.android',
        'com.amazon.amazonvideo.livingroom',
        'com.disney.disneyplus',
        'com.wbd.stream',
        'com.apple.atve.androidtv.appletv',
        'com.plexapp.android',
        'tv.twitch.android.app',
        'tv.pluto.android',
      ]),
    );
    expect(storeCatalog.length, greaterThanOrEqualTo(15));
  });

  test('every entry has a unique package and both descriptions', () {
    final seen = <String>{};
    for (final app in storeCatalog) {
      expect(seen.add(app.package), isTrue, reason: '${app.package} is listed twice');
      expect(app.name.trim(), isNotEmpty, reason: '${app.package} has no name');
      expect(app.ru.trim(), isNotEmpty, reason: '${app.package} has no Russian text');
      expect(app.en.trim(), isNotEmpty, reason: '${app.package} has no English text');
      expect(app.en, isNot(app.ru), reason: '${app.package} repeats one description');
    }
  });

  test('video and audio entries target the TV interface', () {
    for (final app in storeCatalog.where((app) => app.category != StoreCategory.tools)) {
      expect(app.tv, isTrue, reason: '${app.name} must open on Android TV');
    }
  });
}
