import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../repositories/auth_repository.dart';

/// Провайдер стану автентифікації (реєстрація, вхід, скидання та зміна пароля, вихід)
class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepo;
  StreamSubscription<User?>? _authSubscription;

  User? _currentUser;
  bool _isAuthenticated = false;
  bool _isLoading = false;
  bool _rememberMe = true;
  String? _errorMessage;
  String? _lastEmail;
  String? _lastDisplayName;

  AuthProvider({AuthRepository? authRepository})
      : _authRepo = authRepository ?? AuthRepository() {
    _currentUser = _authRepo.currentUser;
    _isAuthenticated = _currentUser != null;
    try {
      _authSubscription = _authRepo.authStateChanges.listen((user) {
        _currentUser = user;
        if (user != null) {
          _isAuthenticated = true;
        }
        notifyListeners();
      });
    } catch (_) {}
  }

  User? get currentUser => _currentUser;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  bool get rememberMe => _rememberMe;
  String? get errorMessage => _errorMessage;
  String? get lastEmail => _currentUser?.email ?? _lastEmail;
  String? get lastDisplayName => _currentUser?.displayName ?? _lastDisplayName;

  void toggleRememberMe() {
    _rememberMe = !_rememberMe;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepo.signUp(
        email: email,
        password: password,
        displayName: displayName,
      );
      _currentUser = _authRepo.currentUser;
      _isAuthenticated = true;
      _lastEmail = email;
      _lastDisplayName = displayName?.trim();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepo.signIn(email: email, password: password);
      _currentUser = _authRepo.currentUser;
      _isAuthenticated = true;
      _lastEmail = email;
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final signedIn = await _authRepo.signInWithGoogle();
      if (signedIn) {
        _currentUser = _authRepo.currentUser;
        _isAuthenticated = true;
      }
      return signedIn;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendPasswordResetEmail({required String email}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepo.sendPasswordResetEmail(email: email);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepo.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _authRepo.signOut();
      _currentUser = null;
      _isAuthenticated = false;
      _lastEmail = null;
      _lastDisplayName = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
