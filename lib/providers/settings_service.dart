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

import 'dart:convert';

import 'package:flauncher/lite_tv/edition.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _use24HourTimeFormatKey = "use_24_hour_time_format";
const _appHighlightAnimationEnabledKey = "app_highlight_animation_enabled";
const _gradientUuidKey = "gradient_uuid";

class SettingsService extends ChangeNotifier {
  final SharedPreferences _sharedPreferences;

  bool get use24HourTimeFormat => _sharedPreferences.getBool(_use24HourTimeFormatKey) ?? true;

  bool get appHighlightAnimationEnabled => _sharedPreferences.getBool(_appHighlightAnimationEnabledKey) ?? true;

  String? get gradientUuid => _sharedPreferences.getString(_gradientUuidKey);

  bool get workspaceContent => _sharedPreferences.getBool('workspace_content') ?? false;

  Future<void> saveWorkspaceContent(bool value) async {
    if (workspaceContent != value) await _sharedPreferences.setBool('workspace_content', value);
  }

  String get workspaceTab => _sharedPreferences.getString('workspace_tab') ?? 'home';
  String? workspaceFocus(String tab) => _sharedPreferences.getString('workspace_focus_' + tab);
  double workspaceOffset(String tab) => _sharedPreferences.getDouble('workspace_offset_' + tab) ?? 0;

  Future<void> saveWorkspaceTab(String tab) async {
    await _sharedPreferences.setString('workspace_tab', tab);
  }

  Future<void> saveWorkspaceFocus(String tab, String focus) async {
    if (workspaceFocus(tab) != focus) await _sharedPreferences.setString('workspace_focus_' + tab, focus);
  }

  Future<void> saveWorkspaceOffset(String tab, double offset) async {
    if (workspaceOffset(tab) != offset) await _sharedPreferences.setDouble('workspace_offset_' + tab, offset);
  }

  bool get darkTheme => _sharedPreferences.getBool('dark_theme') ?? true;
  String get interfaceLanguage => globalEdition ? 'en' : (_sharedPreferences.getString('interface_language') ?? 'ru');
  int get columns => (_sharedPreferences.getInt('grid_columns') ?? 5).clamp(3, 8);
  bool get largeTiles => _sharedPreferences.getBool('large_tiles') ?? false;
  bool get alphabeticalOrder => _sharedPreferences.getBool('alphabetical_order') ?? false;
  bool get useCustomWallpaper => _sharedPreferences.getBool('use_custom_wallpaper') ?? false;
  List<String> get favoritePackages => _sharedPreferences.getStringList('favorite_packages') ?? [];
  List<String> get recentPackages => _sharedPreferences.getStringList('recent_packages') ?? [];

  Future<void> setDarkTheme(bool value) => _save(_sharedPreferences.setBool('dark_theme', value));
  Future<void> setInterfaceLanguage(String value) async {
    if (!globalEdition) await _save(_sharedPreferences.setString('interface_language', value));
  }

  Future<void> setColumns(int value) => _save(_sharedPreferences.setInt('grid_columns', value.clamp(3, 8)));
  Future<void> setLargeTiles(bool value) => _save(_sharedPreferences.setBool('large_tiles', value));
  Future<void> setAlphabeticalOrder(bool value) => _save(_sharedPreferences.setBool('alphabetical_order', value));
  Future<void> setUseCustomWallpaper(bool value) => _save(_sharedPreferences.setBool('use_custom_wallpaper', value));

  Set<String> favoritesFor(Set<String> installed) {
    final hiddenDefaults = _sharedPreferences.getStringList('unstarred_defaults') ?? const [];
    final youtube = const [
      'com.google.android.youtube.tv',
      'com.teamsmart.videomanager.tv',
      'com.teamsmart.videomanager.tv.beta',
      'com.google.android.youtube',
    ].where(installed.contains).firstOrNull;
    const play = 'com.android.vending';
    const aurora = 'com.aurora.store';
    final store = (storePreference == 'aurora' ? [aurora, play] : [play, aurora]).where(installed.contains).firstOrNull;
    final starters = [youtube, store];
    return {
      ...favoritePackages,
      for (final id in starters.whereType<String>())
        if (installed.contains(id) && !hiddenDefaults.contains(id)) id,
    };
  }

  Future<void> toggleFavorite(String packageName, {bool implicit = false}) async {
    final favorites = favoritePackages.toSet();
    final hiddenDefaults = (_sharedPreferences.getStringList('unstarred_defaults') ?? const []).toSet();
    if (implicit || favorites.remove(packageName)) {
      hiddenDefaults.add(packageName);
    } else {
      hiddenDefaults.remove(packageName);
      favorites.add(packageName);
    }
    await _sharedPreferences.setStringList('unstarred_defaults', hiddenDefaults.toList());
    await _save(_sharedPreferences.setStringList('favorite_packages', favorites.toList()));
  }

  Future<void> recordLaunch(String packageName) => _save(
    _sharedPreferences.setStringList('recent_packages', [
      packageName,
      ...recentPackages.where((value) => value != packageName).take(11),
    ]),
  );

  Future<void> _save(Future<bool> result) async {
    await result;
    notifyListeners();
  }

  /// Decoded copies of the JSON-encoded settings. The launcher reads the key
  /// map on every remote key and the input maps while building the home screen,
  /// so the decoded values are kept here and rebuilt only when they change.
  Map<int, String>? _keyMap;
  Map<String, String>? _inputLabels;
  Set<String>? _hiddenInputs;
  Set<String>? _hiddenSections;
  List<String>? _homeOrder;

  int get textPercent => (_sharedPreferences.getInt('text_percent') ?? 110).clamp(90, 140);
  int get overscan => (_sharedPreferences.getInt('overscan') ?? 0).clamp(0, 36);
  String get tileStyle => _sharedPreferences.getString('tile_style') ?? 'color';
  String get storePreference => _sharedPreferences.getString('store_preference') ?? 'auto';
  Future<void> setStorePreference(String value) async {
    if (!const {'auto', 'play', 'aurora'}.contains(value)) return;
    await _sharedPreferences.setString('store_preference', value);
    notifyListeners();
  }

  static const historySections = ['recent', 'recentTv'];
  static const homeSections = [...historySections, 'featured', 'quick', 'channels'];
  List<String> get homeOrder => _homeOrder ??= {
    ...historySections,
    ...(_sharedPreferences.getStringList('home_sections') ?? []).where(homeSections.contains),
    ...homeSections,
  }.toList(growable: false);
  Set<String> get hiddenSections =>
      _hiddenSections ??= (_sharedPreferences.getStringList('hidden_sections') ?? const []).toSet();

  Future<void> setTextPercent(int value) => _save(_sharedPreferences.setInt('text_percent', value.clamp(90, 140)));
  Future<void> setOverscan(int value) => _save(_sharedPreferences.setInt('overscan', value.clamp(0, 36)));
  Future<void> setTileStyle(String value) => _save(_sharedPreferences.setString('tile_style', value));
  Future<void> moveHomeSection(String section, int delta) async {
    final order = [...homeOrder];
    final index = order.indexOf(section);
    if (index < historySections.length || index + delta < historySections.length || index + delta >= order.length) {
      return;
    }
    order.removeAt(index);
    order.insert(index + delta, section);
    _homeOrder = order;
    await _save(_sharedPreferences.setStringList('home_sections', order));
  }

  Future<void> toggleHomeSection(String section) {
    final hidden = hiddenSections;
    if (!hidden.add(section)) hidden.remove(section);
    return _save(_sharedPreferences.setStringList('hidden_sections', hidden.toList()));
  }

  SettingsService(this._sharedPreferences);

  Future<void> setUse24HourTimeFormat(bool value) async {
    await _sharedPreferences.setBool(_use24HourTimeFormatKey, value);
    notifyListeners();
  }

  Future<void> setAppHighlightAnimationEnabled(bool value) async {
    await _sharedPreferences.setBool(_appHighlightAnimationEnabledKey, value);
    notifyListeners();
  }

  Future<void> setGradientUuid(String value) async {
    await _sharedPreferences.setString(_gradientUuidKey, value);
    notifyListeners();
  }

  /// How an input is opened: `direct` starts our own TvView session, `system`
  /// hands the request to the device TV app first.
  String get inputMode => _sharedPreferences.getString('input_mode') ?? 'direct';

  Future<void> setInputMode(String value) async {
    await _save(_sharedPreferences.setString('input_mode', value));
  }

  /// `auto` lets the device decide, otherwise one of Lite, Balanced or Ultra.
  String get performanceProfile => _sharedPreferences.getString('performance_profile') ?? 'auto';

  Future<void> setPerformanceProfile(String value) async {
    if (value != 'auto' && !const {'lite', 'balanced', 'ultra'}.contains(value)) return;
    await _save(_sharedPreferences.setString('performance_profile', value));
  }

  /// Inputs the user hid from the quick access row.
  Set<String> get hiddenInputs =>
      _hiddenInputs ??= (_sharedPreferences.getStringList('hidden_inputs') ?? const []).toSet();

  Future<void> setInputHidden(String id, bool hidden) async {
    final current = hiddenInputs;
    if (!(hidden ? current.add(id) : current.remove(id))) return;
    await _save(_sharedPreferences.setStringList('hidden_inputs', current.toList()..sort()));
  }

  /// Custom names for inputs, keyed by the TvInputManager id.
  Map<String, String> get inputLabels => _inputLabels ??= _decodeMap(_sharedPreferences.getString('input_labels'));

  Future<void> setInputLabel(String id, String label) async {
    final current = Map<String, String>.from(inputLabels);
    final value = label.trim();
    if (value.isEmpty) {
      current.remove(id);
    } else {
      current[id] = value;
    }
    _inputLabels = current;
    await _save(_sharedPreferences.setString('input_labels', _encodeMap(current)));
  }

  /// Remote buttons the user mapped, keyed by scan code or logical key id.
  Map<int, String> get keyMap => _keyMap ??= _decodeKeyMap(_sharedPreferences.getString('key_map'));

  Future<void> setKeyAction(int code, String action) async {
    final current = {for (final entry in keyMap.entries) '${entry.key}': entry.value};
    if (action.isEmpty) {
      current.remove('$code');
    } else {
      current['$code'] = action;
    }
    _keyMap = _decodeKeyMap(_encodeMap(current));
    await _save(_sharedPreferences.setString('key_map', _encodeMap(current)));
  }

  Future<void> clearKeyMap() {
    _keyMap = const {};
    return _save(_sharedPreferences.remove('key_map'));
  }

  /// Set once the launcher has been the default Home, so a later OTA reset is
  /// noticed on the next start.
  bool get homeConfirmed => _sharedPreferences.getBool('home_confirmed') ?? false;

  Future<void> setHomeConfirmed(bool value) async {
    if (homeConfirmed == value) return;
    await _save(_sharedPreferences.setBool('home_confirmed', value));
  }

  Map<String, String> _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is String) entry.key as String: entry.value as String,
      };
    } on FormatException {
      return const {};
    }
  }

  Map<int, String> _decodeKeyMap(String? raw) {
    final decoded = _decodeMap(raw);
    return {for (final entry in decoded.entries) if (int.tryParse(entry.key) case final code?) code: entry.value};
  }

  String _encodeMap(Map<String, String> value) => jsonEncode(value);
}
