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

import 'package:flauncher/providers/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesStorePlatform.instance = InMemorySharedPreferencesStore.empty();
  });

  group('universal device settings', () {
    Future<SettingsService> build() async {
      SharedPreferences.setMockInitialValues({});
      return SettingsService(await SharedPreferences.getInstance());
    }

    test('input mode defaults to direct and round-trips', () async {
      final settings = await build();
      expect(settings.inputMode, 'direct');

      await settings.setInputMode('system');
      expect(settings.inputMode, 'system');

      await settings.setInputMode('direct');
      expect(settings.inputMode, 'direct');
    });

    test('hidden inputs and custom labels survive a reload', () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final settings = SettingsService(preferences);
      await settings.setInputHidden('hdmi-2', true);
      await settings.setInputLabel('hdmi-1', 'Computer');

      final reloaded = SettingsService(preferences);
      expect(reloaded.hiddenInputs, contains('hdmi-2'));
      expect(reloaded.inputLabels['hdmi-1'], 'Computer');

      await reloaded.setInputHidden('hdmi-2', false);
      expect(reloaded.hiddenInputs, isEmpty);
      await reloaded.setInputLabel('hdmi-1', '   ');
      expect(reloaded.inputLabels, isEmpty);
    });

    test('remote keys can be assigned and cleared', () async {
      final settings = await build();
      await settings.setKeyAction(172, 'sources');
      await settings.setKeyAction(568, 'tv');

      expect(settings.keyMap, {172: 'sources', 568: 'tv'});

      await settings.setKeyAction(172, '');
      expect(settings.keyMap, {568: 'tv'});

      await settings.clearKeyMap();
      expect(settings.keyMap, isEmpty);
    });

    test('a broken key map is ignored instead of throwing', () async {
      SharedPreferences.setMockInitialValues({'key_map': 'not json'});
      final settings = SettingsService(await SharedPreferences.getInstance());

      expect(settings.keyMap, isEmpty);
    });

    test('home confirmation is remembered', () async {
      final settings = await build();
      expect(settings.homeConfirmed, isFalse);

      await settings.setHomeConfirmed(true);
      expect(settings.homeConfirmed, isTrue);
    });

    test('decoded maps stay valid after every write', () async {
      final settings = await build();
      final empty = settings.keyMap;
      expect(identical(settings.keyMap, empty), isTrue, reason: 'the key map is decoded once, not per key press');

      await settings.setKeyAction(183, 'sources');
      expect(settings.keyMap, {183: 'sources'});
      await settings.setKeyAction(183, '');
      expect(settings.keyMap, isEmpty);

      await settings.setInputHidden('hdmi-1', true);
      expect(settings.hiddenInputs, {'hdmi-1'});
      await settings.setInputLabel('hdmi-1', 'Console');
      expect(settings.inputLabels, {'hdmi-1': 'Console'});
      expect(identical(settings.inputLabels, settings.inputLabels), isTrue);
    });

    test('home section order is cached and updated on a move', () async {
      final settings = await build();
      final order = settings.homeOrder;
      expect(identical(settings.homeOrder, order), isTrue);

      await settings.moveHomeSection('channels', -1);
      expect(settings.homeOrder.indexOf('channels'), lessThan(order.indexOf('channels')));
      expect(identical(settings.homeOrder, order), isFalse);

      await settings.toggleHomeSection('quick');
      expect(settings.hiddenSections, contains('quick'));
      expect(identical(settings.hiddenSections, settings.hiddenSections), isTrue);
    });
  });

  group("recordLaunch", () {
    Future<SettingsService> build(List<String> recent) async {
      SharedPreferences.setMockInitialValues({'recent_packages': recent});
      final preferences = await SharedPreferences.getInstance();
      return SettingsService(preferences);
    }

    test("moves the launched package to the front", () async {
      final settings = await build(['a', 'b', 'c']);

      await settings.recordLaunch('b');
      expect(settings.recentPackages, ['b', 'a', 'c']);

      await settings.recordLaunch('d');
      expect(settings.recentPackages, ['d', 'b', 'a', 'c']);
    });

    test("keeps twelve entries and notifies listeners", () async {
      final settings = await build([for (var index = 0; index < 20; index++) 'p$index']);
      var notifications = 0;
      settings.addListener(() => notifications++);

      await settings.recordLaunch('new');

      expect(settings.recentPackages.length, 12);
      expect(settings.recentPackages.first, 'new');
      expect(notifications, 1);
    });
  });

  test("setUse24HourTimeFormat", () async {
    final sharedPreferences = await SharedPreferences.getInstance();
    final settingsService = SettingsService(sharedPreferences);

    await settingsService.setUse24HourTimeFormat(true);

    expect(sharedPreferences.getBool("use_24_hour_time_format"), isTrue);
  });

  test("setGradientUuid", () async {
    final sharedPreferences = await SharedPreferences.getInstance();
    final settingsService = SettingsService(sharedPreferences);

    await settingsService.setGradientUuid("4730aa2d-1a90-49a6-9942-ffe82f470e26");

    expect(sharedPreferences.getString("gradient_uuid"), "4730aa2d-1a90-49a6-9942-ffe82f470e26");
  });

  group("getGradientUuid", () {
    test("without uuid from shared preferences", () async {
      final sharedPreferences = await SharedPreferences.getInstance();
      await sharedPreferences.clear();
      final settingsService = SettingsService(sharedPreferences);

      final gradientUuid = settingsService.gradientUuid;

      expect(gradientUuid, null);
    });

    test("with uuid from shared preferences", () async {
      final sharedPreferences = await SharedPreferences.getInstance();
      await sharedPreferences.clear();
      sharedPreferences.setString("gradient_uuid", "4730aa2d-1a90-49a6-9942-ffe82f470e26");
      final settingsService = SettingsService(sharedPreferences);

      final gradientUuid = settingsService.gradientUuid;

      expect(gradientUuid, "4730aa2d-1a90-49a6-9942-ffe82f470e26");
    });
  });

  group("getUse24HourTimeFormat", () {
    test("without value from shared preferences", () async {
      final sharedPreferences = await SharedPreferences.getInstance();
      await sharedPreferences.clear();
      final settingsService = SettingsService(sharedPreferences);

      final use24HourTimeFormat = settingsService.use24HourTimeFormat;

      expect(use24HourTimeFormat, isTrue);
    });

    test("with value from shared preferences", () async {
      final sharedPreferences = await SharedPreferences.getInstance();
      await sharedPreferences.clear();
      sharedPreferences.setBool("use_24_hour_time_format", false);
      final settingsService = SettingsService(sharedPreferences);

      final use24HourTimeFormat = settingsService.use24HourTimeFormat;

      expect(use24HourTimeFormat, isFalse);
    });
  });
}
