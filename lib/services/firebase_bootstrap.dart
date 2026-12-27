import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;
  static bool _available = false;

  static bool get isAvailable => _available;

  static FirebaseOptions get _webOptions => FirebaseOptions(
        apiKey: dotenv.env['FIREBASE_WEB_API_KEY'] ?? '',
        appId: dotenv.env['FIREBASE_WEB_APP_ID'] ?? '',
        messagingSenderId: dotenv.env['FIREBASE_MESSAGING_SENDER_ID'] ?? '',
        projectId: dotenv.env['FIREBASE_PROJECT_ID'] ?? '',
        authDomain: dotenv.env['FIREBASE_AUTH_DOMAIN'] ?? '',
        storageBucket: dotenv.env['FIREBASE_STORAGE_BUCKET'] ?? '',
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
