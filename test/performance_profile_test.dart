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

import 'package:flauncher/lite_tv/performance.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('suggested profile', () {
    test('an Android Go build gets Lite', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 512, lowRam: true, abis: ['arm64-v8a'], sdk: 33);
      expect(capabilities.suggestedProfile, PerformanceProfile.lite);
    });

    test('a small heap gets Lite', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 128, abis: ['arm64-v8a'], sdk: 30);
      expect(capabilities.suggestedProfile, PerformanceProfile.lite);
    });

    test('an old 32-bit firmware gets Lite', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 192, abis: ['armeabi-v7a'], sdk: 28);
      expect(capabilities.suggestedProfile, PerformanceProfile.lite);
    });

    test('a 32-bit device on a modern firmware stays Balanced', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 192, abis: ['armeabi-v7a'], sdk: 30);
      expect(capabilities.suggestedProfile, PerformanceProfile.balanced);
    });

    test('a 64-bit device with a large heap gets Ultra', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 512, abis: ['arm64-v8a'], sdk: 34);
      expect(capabilities.suggestedProfile, PerformanceProfile.ultra);
    });

    test('an unknown device stays Balanced', () {
      const capabilities = DeviceCapabilities();
      expect(capabilities.suggestedProfile, PerformanceProfile.balanced);
    });
  });

  group('profile resolution', () {
    test('the setting wins over the device', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 64, lowRam: true);
      expect(
        resolveProfile(override: 'ultra', capabilities: capabilities),
        PerformanceProfile.ultra,
      );
    });

    test('auto follows the device and ignores unknown values', () {
      const capabilities = DeviceCapabilities(memoryClassMb: 512, abis: ['arm64-v8a'], sdk: 34);
      expect(resolveProfile(override: 'auto', capabilities: capabilities), PerformanceProfile.ultra);
      expect(resolveProfile(override: 'turbo', capabilities: capabilities), PerformanceProfile.ultra);
    });
  });

  group('profile limits', () {
    test('lite keeps motion off and the cache small', () {
      final limits = profileSettingsFor(PerformanceProfile.lite);
      expect(limits.animations, isFalse);
      expect(limits.imageCacheBytes, lessThan(profileSettingsFor(PerformanceProfile.balanced).imageCacheBytes));
    });

    test('ultra allows the largest cache', () {
      final ultra = profileSettingsFor(PerformanceProfile.ultra);
      final balanced = profileSettingsFor(PerformanceProfile.balanced);
      expect(ultra.imageCacheBytes, greaterThan(balanced.imageCacheBytes));
      expect(ultra.animations, isTrue);
    });

    test('applying a profile resizes the image cache', () {
      final cache = ImageCache();
      applyImageCache(profileSettingsFor(PerformanceProfile.lite), cache: cache);
      expect(cache.maximumSizeBytes, 24 << 20);

      applyImageCache(profileSettingsFor(PerformanceProfile.ultra), cache: cache);
      expect(cache.maximumSizeBytes, 160 << 20);
    });
  });

  group('controller', () {
    setUp(() {
      SharedPreferencesStorePlatform.instance = InMemorySharedPreferencesStore.empty();
    });

    Future<PerformanceController> build(Map<String, Object> values) async {
      SharedPreferences.setMockInitialValues(values);
      final settings = SettingsService(await SharedPreferences.getInstance());
      return PerformanceController(settings: settings);
    }

    test('falls back to Balanced when the platform channel is absent', () async {
      final controller = await build({});
      expect(controller.resolved, isFalse);

      await controller.load();

      expect(controller.resolved, isTrue);
      expect(controller.active, PerformanceProfile.balanced);
      expect(controller.automatic, isTrue);
      expect(controller.limits.animations, isTrue);
    });

    test('honours a manual choice and reports it as manual', () async {
      final controller = await build({'performance_profile': 'lite'});
      await controller.load();

      expect(controller.active, PerformanceProfile.lite);
      expect(controller.automatic, isFalse);
      expect(controller.limits.animations, isFalse);
    });

    test('refresh applies a new choice without another device read', () async {
      final controller = await build({});
      await controller.load();
      expect(controller.active, PerformanceProfile.balanced);

      await controller.settings.setPerformanceProfile('ultra');
      controller.refresh();

      expect(controller.active, PerformanceProfile.ultra);
      expect(controller.automatic, isFalse);
      expect(PaintingBinding.instance.imageCache.maximumSizeBytes, 160 << 20);
    });
  });
}
