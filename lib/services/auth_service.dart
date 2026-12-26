import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_profile.dart';
import 'firebase_bootstrap.dart';
import 'local_cache_service.dart';

class AuthService {
  AuthService(this._cache);

  final LocalCacheService _cache;
  bool _googleInitialized = false;

  Future<UserProfile?> restoreSession() async {
    if (FirebaseBootstrap.isAvailable) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        final profile = UserProfile(
          uid: fbUser.uid,
          name: (fbUser.displayName?.trim().isNotEmpty ?? false)
              ? fbUser.displayName!
              : _nameFromEmail(fbUser.email ?? 'Pengguna Sleeply'),
          email: fbUser.email ?? '',
          avatar: _cache.getUser()?.avatar ?? fbUser.photoURL,
          provider: fbUser.providerData
                  .any((p) => p.providerId == GoogleAuthProvider.PROVIDER_ID)
              ? 'google'
              : 'email',
        );
        await _cache.saveUser(profile);
        return profile;
      }
    }
    return _cache.getUser();
  }

  Future<UserProfile> signInWithEmail(String email, String password) async {
    if (FirebaseBootstrap.isAvailable) {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      final profile = UserProfile(
        uid: user.uid,
        name: (user.displayName?.trim().isNotEmpty ?? false)
            ? user.displayName!
            : _nameFromEmail(email),
        email: user.email ?? email.trim(),
        avatar: user.photoURL,
        provider: 'email',
      );
      await _cache.saveUser(profile);
      return profile;
    }

    final profile = UserProfile(
      uid: 'local-${email.trim().hashCode}',
      name: _nameFromEmail(email),
      email: email.trim(),
      provider: 'email',
    );
    await _cache.saveUser(profile);
    return profile;
  }

  Future<UserProfile> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    if (FirebaseBootstrap.isAvailable) {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user!;
      await user.updateDisplayName(name.trim());
      final profile = UserProfile(
        uid: user.uid,
        name: name.trim(),
        email: user.email ?? email.trim(),
        provider: 'email',
      );
      await _cache.saveUser(profile);
      return profile;
    }

    final profile = UserProfile(
      uid: 'local-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      email: email.trim(),
      provider: 'email',
    );
    await _cache.saveUser(profile);
    return profile;
  }

  Future<UserProfile> signInWithGoogle() async {
    if (!FirebaseBootstrap.isAvailable) {
      throw StateError('Firebase belum dikonfigurasi pada perangkat ini.');
    }

    if (kIsWeb) {
      final userCred =
          await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
      final fbUser = userCred.user!;
      final profile = UserProfile(
        uid: fbUser.uid,
        name: fbUser.displayName ?? 'Pengguna Google',
        email: fbUser.email ?? '',
        avatar: fbUser.photoURL,
        provider: 'google',
      );
      await _cache.saveUser(profile);
      return profile;
    }

    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }

    final googleUser = await GoogleSignIn.instance.authenticate();
    final idToken = googleUser.authentication.idToken;
    final authz = await googleUser.authorizationClient.authorizationForScopes(
      const ['email', 'profile'],
    );
    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: authz?.accessToken,
    );

    final userCred =
        await FirebaseAuth.instance.signInWithCredential(credential);
    final fbUser = userCred.user!;
    final profile = UserProfile(
      uid: fbUser.uid,
      name: fbUser.displayName ?? googleUser.displayName ?? 'Pengguna Google',
      email: fbUser.email ?? googleUser.email,
      avatar: fbUser.photoURL ?? googleUser.photoUrl,
      provider: 'google',
    );
    await _cache.saveUser(profile);
    return profile;
  }

  Future<void> updateProfile(UserProfile updated) async {
    if (FirebaseBootstrap.isAvailable) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        await fbUser.updateDisplayName(updated.name);
      }
    }
    await _cache.saveUser(updated);
  }

  Future<void> signOut() async {
    if (FirebaseBootstrap.isAvailable) {
      await FirebaseAuth.instance.signOut();
      if (_googleInitialized) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }
    }
    await _cache.saveUser(null);
    await _cache.setOnboarded(false);
  }

  String _nameFromEmail(String email) {
    final prefix = email.split('@').first;
    final words = prefix
        .replaceAll(RegExp(r'[._-]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return 'Mahasiswa';
    return words
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}
