import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../models/user_profile_model.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_profile_repository.dart';
import '../services/local_storage_service.dart';

/// Safe lookup helpers for screens/sheets that may be mounted without
/// [ProfileProvider] in isolated widget tests.
extension ProfileProviderContextExtension on BuildContext {
  ProfileProvider? maybeWatchProfile() {
    try {
      return watch<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  ProfileProvider? maybeReadProfile() {
    try {
      return read<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}

/// Провайдер профілю користувача та налаштувань (SharedPreferences + Firebase Auth + Firestore)
class ProfileProvider extends ChangeNotifier {
  final AuthRepository _authRepo;
  final LocalStorageService _storage;
  final UserProfileRepository? _profileRepoOverride;
  final String? _explicitUserId;
  StreamSubscription<User?>? _authSubscription;

  String _displayName = 'Alex Morgan';
  String _email = 'alex.morgan@email.com';
  String? _photoUrl;
  MeasurementUnitSystem _unitSystem = MeasurementUnitSystem.metricKm;
  GpsPrecision _gpsPrecision = GpsPrecision.highAccuracy;
  String _localeCode = 'en';
  bool _maintenanceAlerts = true;
  bool _emailNotifications = false;
  bool _isLoading = false;
  String? _errorMessage;

  ProfileProvider({
    AuthRepository? authRepository,
    LocalStorageService? storage,
    UserProfileRepository? userProfileRepository,
    String? userId,
  })  : _authRepo = authRepository ?? AuthRepository(),
        _storage = storage ?? LocalStorageService.instance,
        _profileRepoOverride = userProfileRepository,
        _explicitUserId = userId {
    _unitSystem = _storage.unitSystem;
    _gpsPrecision = _storage.gpsPrecision;
    _localeCode = _storage.localeCode;
    _maintenanceAlerts = _storage.maintenanceAlerts;
    _emailNotifications = _storage.emailNotifications;
    _syncFromUser(_authRepo.currentUser);
    try {
      _authSubscription = _authRepo.authStateChanges.listen((user) {
        _syncFromUser(user);
        notifyListeners();
      });
    } catch (_) {}
  }

  UserProfileRepository? get _effectiveProfileRepo =>
      _profileRepoOverride ??
      (Firebase.apps.isNotEmpty ? FirestoreUserProfileRepository() : null);

  String get displayName => _displayName;
  String get email => _email;
  String? get photoUrl => _photoUrl;
  MeasurementUnitSystem get unitSystem => _unitSystem;
  bool get useMiles => _unitSystem == MeasurementUnitSystem.imperial;
  bool get useMeters => _unitSystem == MeasurementUnitSystem.metricMeters;
  GpsPrecision get gpsPrecision => _gpsPrecision;
  String get localeCode => _localeCode;
  bool get isUkrainian => _localeCode == 'uk';
  bool get maintenanceAlerts => _maintenanceAlerts;
  bool get emailNotifications => _emailNotifications;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get distanceUnit => switch (_unitSystem) {
        MeasurementUnitSystem.imperial => 'mi',
        MeasurementUnitSystem.metricMeters => isUkrainian ? 'м' : 'm',
        MeasurementUnitSystem.metricKm => isUkrainian ? 'км' : 'km',
      };
  String get speedUnit =>
      useMiles ? 'mph' : (isUkrainian ? 'км/год' : 'km/h');
  String get weightUnit => useMiles ? 'lbs' : (isUkrainian ? 'кг' : 'kg');
  String get elevationUnit => useMiles ? 'ft' : (isUkrainian ? 'м' : 'm');
  String get measurementUnitsLabel => switch (_unitSystem) {
        MeasurementUnitSystem.metricKm =>
          isUkrainian ? 'Метрична • км, кг' : 'Metric • km, kg',
        MeasurementUnitSystem.metricMeters =>
          isUkrainian ? 'Метрична • м, кг' : 'Metric • m, kg',
        MeasurementUnitSystem.imperial =>
          isUkrainian ? 'Імперська • mi, lbs' : 'Imperial • mi, lbs',
      };

  double convertDistance(double km) => switch (_unitSystem) {
        MeasurementUnitSystem.metricKm => km,
        MeasurementUnitSystem.metricMeters => km * 1000.0,
        MeasurementUnitSystem.imperial => km * 0.621371,
      };

  double toMetricDistance(double value) => switch (_unitSystem) {
        MeasurementUnitSystem.metricKm => value,
        MeasurementUnitSystem.metricMeters => value / 1000.0,
        MeasurementUnitSystem.imperial => value / 0.621371,
      };

  String formatDistanceValue(double km, {int decimals = 1}) {
    final converted = convertDistance(km);
    if (_unitSystem == MeasurementUnitSystem.metricMeters) {
      return converted.round().toString();
    }
    return converted.toStringAsFixed(decimals);
  }

  double convertSpeed(double kmh) => useMiles ? kmh * 0.621371 : kmh;
  double toMetricSpeed(double value) => useMiles ? value / 0.621371 : value;

  double convertWeight(double kg) => useMiles ? kg * 2.20462 : kg;
  double toMetricWeight(double value) => useMiles ? value / 2.20462 : value;

  double convertElevation(double meters) =>
      useMiles ? meters * 3.28084 : meters;
  double toMetricElevation(double value) =>
      useMiles ? value / 3.28084 : value;

  bool isDistanceComponentUnit(String unit) => unit.toLowerCase() == 'km';

  String formatComponentUnit(String unit) {
    if (isDistanceComponentUnit(unit)) return distanceUnit;
    if (isUkrainian && unit.toLowerCase() == 'hours') return 'год';
    return unit;
  }

  double convertComponentValue(double value, String unit) =>
      isDistanceComponentUnit(unit) ? convertDistance(value) : value;

  double toMetricComponentValue(double value, String unit) =>
      isDistanceComponentUnit(unit) ? toMetricDistance(value) : value;

  void _syncFromUser(User? user) {
    if (user == null) return;
    if (user.email != null && user.email!.isNotEmpty) {
      _email = user.email!;
    }
    if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
      _displayName = user.displayName!.trim();
    } else if (_email.contains('@')) {
      _displayName = _email.split('@').first;
    }
    _photoUrl = user.photoURL;
  }

  Future<void> loadProfile({
    String? fallbackEmail,
    String? fallbackDisplayName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _unitSystem = await _storage.loadUnitSystem();
      _gpsPrecision = await _storage.loadGpsPrecision();
      _localeCode = await _storage.loadLocaleCode();
      _maintenanceAlerts = await _storage.loadMaintenanceAlerts();
      _emailNotifications = await _storage.loadEmailNotifications();

      final user = _authRepo.currentUser;
      final uid = _explicitUserId ?? user?.uid;
      if (user != null) {
        _syncFromUser(user);
      } else {
        if (fallbackEmail != null && fallbackEmail.trim().isNotEmpty) {
          _email = fallbackEmail.trim();
        }
        if (fallbackDisplayName != null &&
            fallbackDisplayName.trim().isNotEmpty) {
          _displayName = fallbackDisplayName.trim();
        } else if (fallbackEmail != null && fallbackEmail.contains('@')) {
          final localPart = fallbackEmail.split('@').first;
          if (localPart.isNotEmpty) {
            _displayName = localPart;
          }
        }
      }

      final profileRepo = _effectiveProfileRepo;
      if (uid != null && uid.isNotEmpty && profileRepo != null) {
        final cloudProfile = await profileRepo.ensureProfileExists(
          userId: uid,
          email: _email,
          displayName: _displayName,
          photoUrl: _photoUrl,
        );
        _displayName = cloudProfile.displayName;
        if (cloudProfile.email.isNotEmpty) {
          _email = cloudProfile.email;
        }
        _photoUrl = cloudProfile.photoUrl ?? _photoUrl;
        _unitSystem = cloudProfile.unitSystem;
        _gpsPrecision = cloudProfile.gpsPrecision;
        _localeCode = cloudProfile.localeCode;
        _maintenanceAlerts = cloudProfile.maintenanceAlerts;
        _emailNotifications = cloudProfile.emailNotifications;
        await _storage.setUnitSystem(_unitSystem);
        await _storage.setGpsPrecision(_gpsPrecision);
        await _storage.setLocaleCode(_localeCode);
        await _storage.setMaintenanceAlerts(_maintenanceAlerts);
        await _storage.setEmailNotifications(_emailNotifications);
      }
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile({
    required String displayName,
    String? email,
    String? photoUrl,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepo.updateProfile(
        displayName: displayName,
        photoUrl: photoUrl,
      );
      final trimmedName = displayName.trim();
      final trimmedEmail = email?.trim();
      final trimmedPhoto = photoUrl?.trim();

      final uid = _explicitUserId ?? _authRepo.currentUser?.uid;
      final profileRepo = _effectiveProfileRepo;
      if (uid != null && uid.isNotEmpty && profileRepo != null) {
        await profileRepo.updateProfileFields(uid, {
          'displayName': trimmedName,
          if (trimmedEmail != null && trimmedEmail.isNotEmpty)
            'email': trimmedEmail,
          'photoUrl': ?trimmedPhoto,
        });
      }

      _displayName = trimmedName;
      if (trimmedEmail != null && trimmedEmail.isNotEmpty) {
        _email = trimmedEmail;
      }
      if (trimmedPhoto != null) {
        _photoUrl = trimmedPhoto;
      }
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _syncPreferences(Map<String, Object?> fields) async {
    final uid = _explicitUserId ?? _authRepo.currentUser?.uid;
    final profileRepo = _effectiveProfileRepo;
    if (uid == null || uid.isEmpty || profileRepo == null) return;
    try {
      await profileRepo.updateProfileFields(uid, fields);
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
    }
  }

  Future<void> _syncPreference(String field, Object value) =>
      _syncPreferences({field: value});

  Future<void> setUnitSystem(MeasurementUnitSystem value) async {
    _unitSystem = value;
    notifyListeners();
    await _storage.setUnitSystem(value);
    await _syncPreferences({
      'unitSystem': value.storageKey,
      'useMiles': value == MeasurementUnitSystem.imperial,
    });
  }

  Future<void> setUseMiles(bool value) => setUnitSystem(
        value ? MeasurementUnitSystem.imperial : MeasurementUnitSystem.metricKm,
      );

  Future<void> setGpsPrecision(GpsPrecision value) async {
    _gpsPrecision = value;
    notifyListeners();
    await _storage.setGpsPrecision(value);
    await _syncPreference('gpsPrecision', value.storageKey);
  }

  Future<void> setLocaleCode(String code) async {
    final normalized = code == 'uk' ? 'uk' : 'en';
    _localeCode = normalized;
    notifyListeners();
    await _storage.setLocaleCode(normalized);
    await _syncPreference('localeCode', normalized);
  }

  Future<void> setMaintenanceAlerts(bool value) async {
    _maintenanceAlerts = value;
    notifyListeners();
    await _storage.setMaintenanceAlerts(value);
    await _syncPreference('maintenanceAlerts', value);
  }

  Future<void> setEmailNotifications(bool value) async {
    _emailNotifications = value;
    notifyListeners();
    await _storage.setEmailNotifications(value);
    await _syncPreference('emailNotifications', value);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
