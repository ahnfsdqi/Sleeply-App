import 'package:flutter/foundation.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/local_cache_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._authService, this._cache);

  final AuthService _authService;
  final LocalCacheService _cache;

  UserProfile? _user;
  bool _onboarded = false;
  bool _isLoading = false;
  String? _errorMessage;

  UserProfile? get user => _user;
  bool get onboarded => _onboarded;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _user != null;

  Future<void> restoreSession() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _user = await _authService.restoreSession();
      _onboarded = _cache.getOnboarded();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithEmail(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _user = await _authService.signInWithEmail(email, password);
      _onboarded = false;
      await _cache.setOnboarded(false);
      return true;
    } catch (e) {
      _errorMessage = _readableAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _user = await _authService.registerWithEmail(name, email, password);
      _onboarded = false;
      await _cache.setOnboarded(false);
      return true;
    } catch (e) {
      _errorMessage = _readableAuthError(e);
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
      _user = await _authService.signInWithGoogle();
      _onboarded = false;
      await _cache.setOnboarded(false);
      return true;
    } catch (e) {
      _errorMessage = _readableAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateProfile({
    required String name,
    String? avatar,
    bool clearAvatar = false,
  }) async {
    if (_user == null) return;
    final updated = _user!.copyWith(
      name: name.trim(),
      avatar: avatar,
      clearAvatar: clearAvatar,
    );
    final savedProfile = await _authService.updateProfile(updated);
    _user = savedProfile;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _onboarded = true;
    await _cache.setOnboarded(true);
    notifyListeners();
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    _onboarded = false;
    _errorMessage = null;
    notifyListeners();
  }

  String _readableAuthError(Object e) {
    final msg = e.toString();
    if (msg.contains('wrong-password') || msg.contains('invalid-credential')) {
      return 'Email atau kata sandi tidak sesuai.';
    }
    if (msg.contains('user-not-found')) {
      return 'Akun tidak ditemukan. Silakan daftar terlebih dahulu.';
    }
    if (msg.contains('email-already-in-use')) {
      return 'Email ini sudah terdaftar.';
    }
    if (msg.contains('network-request-failed')) {
      return 'Koneksi internet tidak tersedia.';
    }
    return msg.replaceFirst('Exception: ', '').replaceFirst('StateError: ', '');
  }
}
