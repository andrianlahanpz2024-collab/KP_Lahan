import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../repositories/auth_repository.dart';
import '../services/local_storage_service.dart';

/// Провайдер профілю користувача та локальних налаштувань (SharedPreferences + Firebase Auth)
class ProfileProvider extends ChangeNotifier {
  final AuthRepository _authRepo;
  final LocalStorageService _storage;
  StreamSubscription<User?>? _authSubscription;

  String _displayName = 'Alex Morgan';
  String _email = 'alex.morgan@email.com';
  String? _photoUrl;
  bool _useMiles = false;
  bool _maintenanceAlerts = true;
  bool _emailNotifications = false;
  bool _isLoading = false;
  String? _errorMessage;

  ProfileProvider({
    AuthRepository? authRepository,
    LocalStorageService? storage,
  })  : _authRepo = authRepository ?? AuthRepository(),
        _storage = storage ?? LocalStorageService.instance {
    _useMiles = _storage.useMiles;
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

  String get displayName => _displayName;
  String get email => _email;
  String? get photoUrl => _photoUrl;
  bool get useMiles => _useMiles;
  bool get maintenanceAlerts => _maintenanceAlerts;
  bool get emailNotifications => _emailNotifications;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get distanceUnit => _useMiles ? 'mi' : 'km';
  String get weightUnit => _useMiles ? 'lbs' : 'kg';
  String get measurementUnitsLabel =>
      _useMiles ? 'Imperial • mi, lbs' : 'Metric • km, kg';

  double convertDistance(double km) => _useMiles ? km * 0.621371 : km;
  double convertWeight(double kg) => _useMiles ? kg * 2.20462 : kg;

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
      _useMiles = await _storage.loadUseMiles();
      _maintenanceAlerts = await _storage.loadMaintenanceAlerts();
      _emailNotifications = await _storage.loadEmailNotifications();

      final user = _authRepo.currentUser;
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
      _displayName = displayName.trim();
      if (email != null && email.trim().isNotEmpty) {
        _email = email.trim();
      }
      if (photoUrl != null) {
        _photoUrl = photoUrl.trim();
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

  Future<void> setUseMiles(bool value) async {
    _useMiles = value;
    notifyListeners();
    await _storage.setUseMiles(value);
  }

  Future<void> setMaintenanceAlerts(bool value) async {
    _maintenanceAlerts = value;
    notifyListeners();
    await _storage.setMaintenanceAlerts(value);
  }

  Future<void> setEmailNotifications(bool value) async {
    _emailNotifications = value;
    notifyListeners();
    await _storage.setEmailNotifications(value);
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
