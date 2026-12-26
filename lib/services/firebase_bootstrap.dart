import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;
  static bool _available = false;

  static bool get isAvailable => _available;

  static const FirebaseOptions _webOptions = FirebaseOptions(
    apiKey: 'AIzaSyCJfJIKBEf3idbJGFaqgqNfC6tkUCIhOK8',
    appId: '1:812593179124:web:c85432872c344a81cb31a1',
    messagingSenderId: '812593179124',
    projectId: 'sleeply-2ad91',
    authDomain: 'sleeply-2ad91.firebaseapp.com',
    storageBucket: 'sleeply-2ad91.firebasestorage.app',
  );

  /// Menginisialisasi Firebase untuk Web (FirebaseOptions) dan Mobile (google-services.json).
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      if (kIsWeb) {
        await Firebase.initializeApp(options: _webOptions);
      } else {
        await Firebase.initializeApp();
      }
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      _available = true;
    } catch (e) {
      _available = false;
      debugPrint('Firebase fallback ke mode offline lokal: $e');
    }
  }
}
