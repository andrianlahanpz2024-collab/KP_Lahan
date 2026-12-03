import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bike_diary_models.dart';

/// Сервіс локального збереження налаштувань і даних гаража через SharedPreferences
class LocalStorageService {
  static const String _keyUseMiles = 'bike_diary_use_miles';
  static const String _keyMaintenanceAlerts = 'bike_diary_maintenance_alerts';
  static const String _keyEmailNotifications = 'bike_diary_email_notifications';
  static const String _keyBikes = 'bike_diary_bikes_json';
  static const String _keyServiceLogs = 'bike_diary_service_logs_json';

  LocalStorageService._();

  static final LocalStorageService instance = LocalStorageService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  // ===================== USER & APP SETTINGS =====================

  bool get useMiles => _prefs?.getBool(_keyUseMiles) ?? false;

  Future<bool> loadUseMiles() async {
    final prefs = await _ensurePrefs();
    return prefs.getBool(_keyUseMiles) ?? false;
  }

  Future<void> setUseMiles(bool value) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(_keyUseMiles, value);
  }

  bool get maintenanceAlerts =>
      _prefs?.getBool(_keyMaintenanceAlerts) ?? true;

  Future<bool> loadMaintenanceAlerts() async {
    final prefs = await _ensurePrefs();
    return prefs.getBool(_keyMaintenanceAlerts) ?? true;
  }

  Future<void> setMaintenanceAlerts(bool value) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(_keyMaintenanceAlerts, value);
  }

  bool get emailNotifications =>
      _prefs?.getBool(_keyEmailNotifications) ?? false;

  Future<bool> loadEmailNotifications() async {
    final prefs = await _ensurePrefs();
    return prefs.getBool(_keyEmailNotifications) ?? false;
  }

  Future<void> setEmailNotifications(bool value) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(_keyEmailNotifications, value);
  }

  // ===================== GARAGE & MAINTENANCE JSON =====================

  List<BikeModel>? getCachedBikes() {
    final raw = _prefs?.getString(_keyBikes);
    return _decodeBikes(raw);
  }

  Future<List<BikeModel>?> loadBikes() async {
    final prefs = await _ensurePrefs();
    return _decodeBikes(prefs.getString(_keyBikes));
  }

  Future<void> saveBikes(List<BikeModel> bikes) async {
    final prefs = await _ensurePrefs();
    final encoded = jsonEncode(bikes.map((b) => b.toJson()).toList());
    await prefs.setString(_keyBikes, encoded);
  }

  List<ServiceEntry>? getCachedServiceLogs() {
    final raw = _prefs?.getString(_keyServiceLogs);
    return _decodeServiceLogs(raw);
  }

  Future<List<ServiceEntry>?> loadServiceLogs() async {
    final prefs = await _ensurePrefs();
    return _decodeServiceLogs(prefs.getString(_keyServiceLogs));
  }

  Future<void> saveServiceLogs(List<ServiceEntry> logs) async {
    final prefs = await _ensurePrefs();
    final encoded = jsonEncode(logs.map((e) => e.toJson()).toList());
    await prefs.setString(_keyServiceLogs, encoded);
  }

  Future<void> clearGarageData() async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_keyBikes);
    await prefs.remove(_keyServiceLogs);
  }

  List<BikeModel>? _decodeBikes(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(BikeModel.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  List<ServiceEntry>? _decodeServiceLogs(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ServiceEntry.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }
}
