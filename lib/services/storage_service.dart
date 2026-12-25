import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';

class StorageService {
  static const _settingsKey = 'k20_settings_v1';
  static const _devicesKey = 'k20_devices_v1';

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return const AppSettings();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppSettings.fromJson(map);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<ManagedDevice>> loadDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_devicesKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ManagedDevice.fromJson)
          .where((d) => d.mac.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveDevices(List<ManagedDevice> devices) async {
    final prefs = await SharedPreferences.getInstance();
    final list = devices.map((d) => d.toJson()).toList();
    await prefs.setString(_devicesKey, jsonEncode(list));
  }
}
