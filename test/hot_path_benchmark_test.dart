/*
 * FLauncher
 * Copyright (C) 2021  Étienne Fesser
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

// A benchmark, not a gate: it prints the cost of the work that used to run on
// every remote key press and every frame. Timings are machine specific, so CI
// only checks that the calls still return the expected values.
import 'dart:collection';
import 'dart:convert';

import 'package:flauncher/database.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  const rounds = 20000;

  setUp(() {
    SharedPreferencesStorePlatform.instance = InMemorySharedPreferencesStore.empty();
  });

  test('key map: decoding on every read versus a cached map', () async {
    final keys = {for (var code = 150; code < 200; code++) '$code': 'sources'};
    SharedPreferences.setMockInitialValues({'key_map': jsonEncode(keys)});
    final settings = SettingsService(await SharedPreferences.getInstance());

    final decoding = Stopwatch()..start();
    for (var i = 0; i < rounds; i++) {
      (jsonDecode(jsonEncode(keys)) as Map).length;
    }
    decoding.stop();

    final cached = Stopwatch()..start();
    for (var i = 0; i < rounds; i++) {
      settings.keyMap.length;
    }
    cached.stop();

    print(
      'keyMap $rounds reads: decode=${decoding.elapsedMicroseconds}us cached=${cached.elapsedMicroseconds}us '
      '(${(decoding.elapsedMicroseconds / (cached.elapsedMicroseconds == 0 ? 1 : cached.elapsedMicroseconds)).toStringAsFixed(1)}x)',
    );
    expect(settings.keyMap.length, keys.length);
  });

  test('home order: rebuilding the list versus a cached list', () async {
    SharedPreferences.setMockInitialValues({'home_sections': ['quick', 'featured', 'channels']});
    final settings = SettingsService(await SharedPreferences.getInstance());
    const sections = ['recent', 'recentTv'];

    final rebuilding = Stopwatch()..start();
    for (var i = 0; i < rounds; i++) {
      final order = {...sections, ...['quick', 'featured', 'channels'], ...sections}.toList();
      order.length;
    }
    rebuilding.stop();

    final cached = Stopwatch()..start();
    for (var i = 0; i < rounds; i++) {
      settings.homeOrder.length;
    }
    cached.stop();

    print(
      'homeOrder $rounds reads: rebuild=${rebuilding.elapsedMicroseconds}us cached=${cached.elapsedMicroseconds}us',
    );
    expect(settings.homeOrder.length, greaterThan(sections.length));
  });

  test('categories: copying the tree versus one snapshot', () {
    final category = Category(
      id: 1,
      name: 'Applications',
      sort: CategorySort.manual,
      type: CategoryType.grid,
      rowHeight: 110,
      columnsCount: 6,
      order: 0,
    );
    final apps = [
      for (var index = 0; index < 400; index++)
        App(
          packageName: 'app.$index',
          name: 'App $index',
          version: '1.0',
          hidden: false,
          sideloaded: false,
        ),
    ];
    final rows = [CategoryWithApps(category, apps)];
    final snapshot = List<CategoryWithApps>.unmodifiable([
      for (final row in rows) CategoryWithApps(row.category, List<App>.unmodifiable(row.applications)),
    ]);

    final copying = Stopwatch()..start();
    for (var i = 0; i < 500; i++) {
      rows.map((item) => CategoryWithApps(item.category, UnmodifiableListView(item.applications))).toList(growable: false);
    }
    copying.stop();

    final reuse = Stopwatch()..start();
    for (var i = 0; i < 500; i++) {
      snapshot.length;
    }
    reuse.stop();

    print(
      'categories 500 reads of 400 apps: copy=${copying.elapsedMicroseconds}us snapshot=${reuse.elapsedMicroseconds}us',
    );
    expect(snapshot.single.applications, hasLength(400));
  });
}
