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

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../providers/settings_service.dart';
import 'system/platform_system.dart';

/// How much work the launcher may spend on visuals and caching.
///
/// Lite is for Android Go style televisions and 32-bit boxes with an old
/// firmware, Ultra only when the device reports real headroom.
enum PerformanceProfile {
  lite('lite', 'Lite'),
  balanced('balanced', 'Balanced'),
  ultra('ultra', 'Ultra');

  const PerformanceProfile(this.id, this.label);

  final String id;
  final String label;

  static PerformanceProfile? byId(String id) => switch (id) {
    'lite' => PerformanceProfile.lite,
    'balanced' => PerformanceProfile.balanced,
    'ultra' => PerformanceProfile.ultra,
    _ => null,
  };
}

/// Facts the firmware reports that decide how much the launcher can afford.
class DeviceCapabilities {
  const DeviceCapabilities({this.memoryClassMb = 0, this.lowRam = false, this.abis = const [], this.sdk = 0});

  factory DeviceCapabilities.fromReport(DeviceReport report) => DeviceCapabilities(
    memoryClassMb: report.memoryClassMb,
    lowRam: report.lowRam,
    abis: report.abis,
    sdk: report.sdk,
  );

  final int memoryClassMb;
  final bool lowRam;
  final List<String> abis;
  final int sdk;

  bool get isArm32 => abis.isNotEmpty && abis.first == 'armeabi-v7a';

  /// The device says how much it can take; the rules stay visible so a user can
  /// override them and a bug report can explain the choice.
  PerformanceProfile get suggestedProfile {
    if (lowRam) return PerformanceProfile.lite;
    if (memoryClassMb > 0 && memoryClassMb <= 128) return PerformanceProfile.lite;
    if (isArm32 && sdk > 0 && sdk < 30) return PerformanceProfile.lite;
    if (!isArm32 && memoryClassMb >= 512) return PerformanceProfile.ultra;
    return PerformanceProfile.balanced;
  }

  Map<String, Object?> toJson() => {
    'memoryClass': memoryClassMb,
    'lowRam': lowRam,
    'abis': abis,
    'sdk': sdk,
    'suggested': suggestedProfile.id,
  };
}

/// Limits that belong to a profile. Artwork stays enabled everywhere: it is
/// the difference between a launcher and a list of names.
class ProfileSettings {
  const ProfileSettings({required this.profile, required this.animations, required this.imageCacheBytes});

  final PerformanceProfile profile;
  final bool animations;
  final int imageCacheBytes;
}

ProfileSettings profileSettingsFor(PerformanceProfile profile) => switch (profile) {
  PerformanceProfile.lite => const ProfileSettings(
    profile: PerformanceProfile.lite,
    animations: false,
    imageCacheBytes: 24 << 20,
  ),
  PerformanceProfile.balanced => const ProfileSettings(
    profile: PerformanceProfile.balanced,
    animations: true,
    imageCacheBytes: 64 << 20,
  ),
  PerformanceProfile.ultra => const ProfileSettings(
    profile: PerformanceProfile.ultra,
    animations: true,
    imageCacheBytes: 160 << 20,
  ),
};

/// The user's own choice wins, otherwise the device decides.
PerformanceProfile resolveProfile({
  required String override,
  required DeviceCapabilities capabilities,
}) => PerformanceProfile.byId(override) ?? capabilities.suggestedProfile;

/// Applies the cache budget of the profile to the shared image cache.
void applyImageCache(ProfileSettings settings, {ImageCache? cache}) {
  final target = cache ?? PaintingBinding.instance.imageCache;
  target.maximumSizeBytes = settings.imageCacheBytes;
  target.maximumSize = 1000;
}

/// Resolves the profile once per start and keeps it in sync with the setting.
class PerformanceController extends ChangeNotifier {
  PerformanceController({required this.settings, this.system = const PlatformSystem()});

  final SettingsService settings;
  final PlatformSystem system;

  DeviceCapabilities _capabilities = const DeviceCapabilities();
  PerformanceProfile _active = PerformanceProfile.balanced;
  bool _resolved = false;

  DeviceCapabilities get capabilities => _capabilities;
  PerformanceProfile get active => _active;
  ProfileSettings get limits => profileSettingsFor(_active);
  bool get resolved => _resolved;

  /// True when the profile comes from the device instead of the setting.
  bool get automatic => PerformanceProfile.byId(settings.performanceProfile) == null;

  Future<void> load() async {
    try {
      _capabilities = DeviceCapabilities.fromReport(await system.report());
    } on PlatformException {
      _capabilities = const DeviceCapabilities();
    } on MissingPluginException {
      _capabilities = const DeviceCapabilities();
    }
    _resolved = true;
    _apply();
  }

  /// Called when the user changes the profile in settings.
  void refresh() => _apply();

  void _apply() {
    final next = resolveProfile(override: settings.performanceProfile, capabilities: _capabilities);
    final changed = next != _active;
    _active = next;
    applyImageCache(profileSettingsFor(next));
    if (changed) notifyListeners();
  }
}
