import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreference { light, dark, system }

class SettingsService {
  SettingsService();

  SharedPreferences? _prefs;

  static const _keyUserName = 'user_name';
  static const _keyUserInitials = 'user_initials';
  static const _keyRemoveBgApiKey = 'remove_bg_api_key_enc';
  static const _keyDefaultStampOpacity = 'default_stamp_opacity';
  static const _keyDefaultAnnotationColor = 'default_annotation_color';
  static const _keyAutoSaveInterval = 'auto_save_interval';
  static const _keyTheme = 'theme';
  static const _keyRecentFiles = 'recent_files';
  static const _keyWindowBounds = 'window_bounds';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String> get userName async =>
      (await prefs).getString(_keyUserName) ?? 'User';

  Future<void> setUserName(String value) async =>
      (await prefs).setString(_keyUserName, value);

  Future<String> get userInitials async =>
      (await prefs).getString(_keyUserInitials) ?? 'U';

  Future<void> setUserInitials(String value) async =>
      (await prefs).setString(_keyUserInitials, value);

  Future<String?> get removeBgApiKey async {
    final encoded = (await prefs).getString(_keyRemoveBgApiKey);
    if (encoded == null) return null;
    try {
      return utf8.decode(base64Decode(encoded));
    } catch (_) {
      return null;
    }
  }

  Future<void> setRemoveBgApiKey(String? value) async {
    final p = await prefs;
    if (value == null || value.isEmpty) {
      await p.remove(_keyRemoveBgApiKey);
    } else {
      await p.setString(_keyRemoveBgApiKey, base64Encode(utf8.encode(value)));
    }
  }

  Future<double> get defaultStampOpacity async =>
      (await prefs).getDouble(_keyDefaultStampOpacity) ?? 1.0;

  Future<void> setDefaultStampOpacity(double value) async =>
      (await prefs).setDouble(_keyDefaultStampOpacity, value);

  Future<int> get defaultAnnotationColor async =>
      (await prefs).getInt(_keyDefaultAnnotationColor) ?? 0xFFFFFF00;

  Future<void> setDefaultAnnotationColor(int value) async =>
      (await prefs).setInt(_keyDefaultAnnotationColor, value);

  Future<int> get autoSaveInterval async =>
      (await prefs).getInt(_keyAutoSaveInterval) ?? 0;

  Future<void> setAutoSaveInterval(int minutes) async =>
      (await prefs).setInt(_keyAutoSaveInterval, minutes);

  Future<AppThemePreference> get themePreference async {
    final value = (await prefs).getString(_keyTheme) ?? 'system';
    return AppThemePreference.values.byName(value);
  }

  Future<void> setThemePreference(AppThemePreference pref) async =>
      (await prefs).setString(_keyTheme, pref.name);

  ThemeMode themeModeFromPreference(AppThemePreference pref) {
    switch (pref) {
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }

  Future<List<String>> get recentFiles async {
    final json = (await prefs).getString(_keyRecentFiles);
    if (json == null) return [];
    return (jsonDecode(json) as List).cast<String>();
  }

  Future<void> addRecentFile(String path) async {
    final list = await recentFiles;
    list.remove(path);
    list.insert(0, path);
    while (list.length > 20) {
      list.removeLast();
    }
    await (await prefs).setString(_keyRecentFiles, jsonEncode(list));
  }

  Future<void> saveWindowBounds(double x, double y, double w, double h) async {
    await (await prefs).setString(
      _keyWindowBounds,
      jsonEncode({'x': x, 'y': y, 'w': w, 'h': h}),
    );
  }

  Future<({double x, double y, double w, double h})?> getWindowBounds() async {
    final json = (await prefs).getString(_keyWindowBounds);
    if (json == null) return null;
    final map = jsonDecode(json) as Map<String, dynamic>;
    return (
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      w: (map['w'] as num).toDouble(),
      h: (map['h'] as num).toDouble(),
    );
  }
}
