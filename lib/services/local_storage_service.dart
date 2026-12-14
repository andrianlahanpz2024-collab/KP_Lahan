import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bike_diary_models.dart';

/// Запис черги офлайн-медіа, що очікує завантаження в хмарне сховище
class PendingOfflineMedia {
  final String tripId;
  final String localPath;
  final bool isVideo;
  final DateTime createdAt;

  const PendingOfflineMedia({
    required this.tripId,
    required this.localPath,
    required this.isVideo,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'tripId': tripId,
        'localPath': localPath,
        'isVideo': isVideo,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PendingOfflineMedia.fromJson(Map<String, dynamic> json) {
    return PendingOfflineMedia(
      tripId: (json['tripId'] as String?) ?? '',
      localPath: (json['localPath'] as String?) ?? '',
      isVideo: json['isVideo'] == true,
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

/// Сервіс локального збереження налаштувань, даних гаража та офлайн-черги поїздок/медіа (SharedPreferences)
class LocalStorageService {
  static const String _keyUseMiles = 'bike_diary_use_miles';
  static const String _keyUnitSystem = 'bike_diary_unit_system';
  static const String _keyGpsPrecision = 'bike_diary_gps_precision';
  static const String _keyLocaleCode = 'bike_diary_locale_code';
  static const String _keyMaintenanceAlerts = 'bike_diary_maintenance_alerts';
  static const String _keyEmailNotifications = 'bike_diary_email_notifications';
  static const String _keyNotifications = 'bike_diary_notifications';
  static const String _keyWearAlertLevels = 'bike_diary_wear_alert_levels';
  static const String _keyBikes = 'bike_diary_bikes_json';
  static const String _keyServiceLogs = 'bike_diary_service_logs_json';
  static const String _keyPendingBikeIds = 'bike_diary_pending_bike_ids_json';
  static const String _keyPendingServiceIds =
      'bike_diary_pending_service_ids_json';
  static const String _keyTrips = 'bike_diary_trips_json';
  static const String _keyPendingTripIds = 'bike_diary_pending_trip_ids_json';
  static const String _keyPendingMediaQueue = 'bike_diary_pending_media_json';

  LocalStorageService._();

  static final LocalStorageService instance = LocalStorageService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  // USER & APP SETTINGS 

  bool get useMiles => unitSystem == MeasurementUnitSystem.imperial;

  Future<bool> loadUseMiles() async {
    final loaded = await loadUnitSystem();
    return loaded == MeasurementUnitSystem.imperial;
  }

  Future<void> setUseMiles(bool value) async {
    await setUnitSystem(
      value ? MeasurementUnitSystem.imperial : MeasurementUnitSystem.metricKm,
    );
  }

  MeasurementUnitSystem get unitSystem => MeasurementUnitSystem.fromStorageKey(
        _prefs?.getString(_keyUnitSystem),
        legacyUseMiles: _prefs?.getBool(_keyUseMiles) ?? false,
      );

  Future<MeasurementUnitSystem> loadUnitSystem() async {
    final prefs = await _ensurePrefs();
    return MeasurementUnitSystem.fromStorageKey(
      prefs.getString(_keyUnitSystem),
      legacyUseMiles: prefs.getBool(_keyUseMiles) ?? false,
    );
  }

  Future<void> setUnitSystem(MeasurementUnitSystem value) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyUnitSystem, value.storageKey);
    await prefs.setBool(_keyUseMiles, value == MeasurementUnitSystem.imperial);
  }

  GpsPrecision get gpsPrecision =>
      GpsPrecision.fromStorageKey(_prefs?.getString(_keyGpsPrecision));

  Future<GpsPrecision> loadGpsPrecision() async {
    final prefs = await _ensurePrefs();
    return GpsPrecision.fromStorageKey(prefs.getString(_keyGpsPrecision));
  }

  Future<void> setGpsPrecision(GpsPrecision value) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyGpsPrecision, value.storageKey);
  }

  String get localeCode =>
      (_prefs?.getString(_keyLocaleCode) == 'uk') ? 'uk' : 'en';

  Future<String> loadLocaleCode() async {
    final prefs = await _ensurePrefs();
    return prefs.getString(_keyLocaleCode) == 'uk' ? 'uk' : 'en';
  }

  Future<void> setLocaleCode(String code) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyLocaleCode, code == 'uk' ? 'uk' : 'en');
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

  // GARAGE & MAINTENANCE JSON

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
    await prefs.remove(_keyPendingBikeIds);
    await prefs.remove(_keyPendingServiceIds);
  }

  // NOTIFICATIONS & WEAR ALERT DEDUPLICATION

  List<AppNotificationModel> getCachedNotifications() {
    final raw = _prefs?.getString(_keyNotifications);
    return _decodeNotifications(raw);
  }

  Future<List<AppNotificationModel>> loadNotifications() async {
    final prefs = await _ensurePrefs();
    return _decodeNotifications(prefs.getString(_keyNotifications));
  }

  Future<void> saveNotifications(List<AppNotificationModel> items) async {
    final prefs = await _ensurePrefs();
    final encoded = jsonEncode(items.map((n) => n.toJson()).toList());
    await prefs.setString(_keyNotifications, encoded);
  }

  Map<String, String> getWearAlertLevels() {
    final raw = _prefs?.getString(_keyWearAlertLevels);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveWearAlertLevels(Map<String, String> levels) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_keyWearAlertLevels, jsonEncode(levels));
  }

  // TRIPS & OFFLINE SYNC QUEUE

  List<TripModel>? getCachedTrips() {
    final raw = _prefs?.getString(_keyTrips);
    return _decodeTrips(raw);
  }

  Future<List<TripModel>?> loadTrips() async {
    final prefs = await _ensurePrefs();
    return _decodeTrips(prefs.getString(_keyTrips));
  }

  Future<void> saveTrips(List<TripModel> trips) async {
    final prefs = await _ensurePrefs();
    final encoded = jsonEncode(trips.map((t) => t.toJson()).toList());
    await prefs.setString(_keyTrips, encoded);
  }

  List<String> _getStringIdQueue(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<String>().toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _enqueueStringId(String key, String id) async {
    if (id.trim().isEmpty) return;
    final prefs = await _ensurePrefs();
    final current = _getStringIdQueue(key).toList();
    if (!current.contains(id)) {
      current.add(id);
      await prefs.setString(key, jsonEncode(current));
    }
  }

  Future<void> _removeStringId(String key, String id) async {
    final prefs = await _ensurePrefs();
    final current = _getStringIdQueue(key).toList()..remove(id);
    await prefs.setString(key, jsonEncode(current));
  }

  List<String> getPendingBikeIds() => _getStringIdQueue(_keyPendingBikeIds);

  Future<void> enqueuePendingBikeId(String bikeId) =>
      _enqueueStringId(_keyPendingBikeIds, bikeId);

  Future<void> removePendingBikeId(String bikeId) =>
      _removeStringId(_keyPendingBikeIds, bikeId);

  List<String> getPendingServiceIds() =>
      _getStringIdQueue(_keyPendingServiceIds);

  Future<void> enqueuePendingServiceId(String entryId) =>
      _enqueueStringId(_keyPendingServiceIds, entryId);

  Future<void> removePendingServiceId(String entryId) =>
      _removeStringId(_keyPendingServiceIds, entryId);

  List<String> getPendingTripIds() => _getStringIdQueue(_keyPendingTripIds);

  Future<void> enqueuePendingTripId(String tripId) =>
      _enqueueStringId(_keyPendingTripIds, tripId);

  Future<void> removePendingTripId(String tripId) =>
      _removeStringId(_keyPendingTripIds, tripId);

  List<PendingOfflineMedia> getPendingMediaQueue() {
    final raw = _prefs?.getString(_keyPendingMediaQueue);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PendingOfflineMedia.fromJson)
          .where((item) => item.tripId.isNotEmpty && item.localPath.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePendingMediaQueue(List<PendingOfflineMedia> items) async {
    final prefs = await _ensurePrefs();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_keyPendingMediaQueue, encoded);
  }

  Future<void> enqueuePendingMedia(PendingOfflineMedia item) async {
    final current = getPendingMediaQueue().toList();
    final exists = current.any(
      (e) => e.tripId == item.tripId && e.localPath == item.localPath,
    );
    if (!exists) {
      current.add(item);
      await savePendingMediaQueue(current);
    }
  }

  Future<void> removePendingMedia({
    required String tripId,
    required String localPath,
  }) async {
    final current = getPendingMediaQueue()
        .where((e) => !(e.tripId == tripId && e.localPath == localPath))
        .toList();
    await savePendingMediaQueue(current);
  }

  List<TripModel>? _decodeTrips(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TripModel.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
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

  List<AppNotificationModel> _decodeNotifications(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AppNotificationModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
