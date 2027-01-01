import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/active_sleep_session.dart';
import '../models/app_settings.dart';
import '../models/itunes_track.dart';
import '../models/pending_sleep_session.dart';
import '../models/sleep_notification_log.dart';
import '../models/sleep_record.dart';
import '../models/sleep_schedule.dart';
import '../models/user_profile.dart';

class LocalCacheService {
  LocalCacheService(this._prefs);

  final SharedPreferences _prefs;

  static const _kOnboarded = 'sleeply_onboarded_v1';
  static const _kUser = 'sleeply_user_v1';
  static const _kUserAvatarPrefix = 'sleeply_user_avatar_v1_';
  static const _kSchedules = 'sleeply_schedules_v1';
  static const _kHistory = 'sleeply_history_v1';
  static const _kSettings = 'sleeply_settings_v1';
  static const _kItunesCatalog = 'sleeply_itunes_catalog_v1';
  static const _kActiveSession = 'sleeply_active_sleep_session_v1';
  static const _kPendingSleep = 'sleeply_pending_sleep_start_time_v1';
  static const _kNotificationLogs = 'sleeply_notification_logs_v1';

  /// Key lokal yang menyimpan data milik akun tertentu wajib terikat UID
  /// agar akun yang berbeda tidak saling membaca/menimpa data.
  String _userScopedKey(String base, String uid) {
    final normalized = uid.trim().isEmpty ? 'local-user' : uid.trim();
    return '${base}_$normalized';
  }

  static Future<LocalCacheService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalCacheService(prefs);
  }

  // ============================================================
  // ONBOARDING
  // ============================================================

  bool getOnboarded() => _prefs.getBool(_kOnboarded) ?? false;

  Future<void> setOnboarded(bool value) async {
    await _prefs.setBool(_kOnboarded, value);
  }

  // ============================================================
  // USER PROFILE
  // ============================================================

  UserProfile? getUser() {
    final raw = _prefs.getString(_kUser);

    if (raw == null || raw.isEmpty) return null;

    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  String _userAvatarKey(String uid) {
    final encodedUid = base64Url.encode(utf8.encode(uid));
    return '$_kUserAvatarPrefix$encodedUid';
  }

  /// Mengambil foto profil yang disimpan khusus untuk akun.
  /// Data foto tetap tersedia setelah pengguna logout.
  String? getUserAvatar(String uid) {
    final value = _prefs.getString(_userAvatarKey(uid));

    if (value == null || value.trim().isEmpty) {
      return null;
    }

    return value;
  }

  /// Menyimpan lokasi foto profil berdasarkan UID pengguna.
  Future<void> saveUserAvatarPath(String uid, String path) async {
    final value = path.trim();

    if (value.isEmpty) return;

    await _prefs.setString(_userAvatarKey(uid), value);
  }

  /// Menyalin foto dari cache sementara image_picker
  /// ke folder aplikasi yang persisten.
  Future<String> persistUserAvatar({
    required String uid,
    required String sourcePath,
  }) async {
    final value = sourcePath.trim();

    if (value.isEmpty) {
      throw ArgumentError.value(sourcePath, 'sourcePath', 'Path foto kosong.');
    }

    // Apabila foto berasal dari URL, simpan URL-nya.
    final lowerValue = value.toLowerCase();

    if (lowerValue.startsWith('https://') || lowerValue.startsWith('http://')) {
      await saveUserAvatarPath(uid, value);
      return value;
    }

    final sourceFile = File(value);

    if (!await sourceFile.exists()) {
      throw FileSystemException('File foto profil tidak ditemukan', value);
    }

    // Menggunakan folder permanen milik aplikasi.
    final appDirectory = await getApplicationSupportDirectory();

    final avatarDirectory = Directory(
      '${appDirectory.path}'
      '${Platform.pathSeparator}'
      'profile_avatars',
    );

    await avatarDirectory.create(recursive: true);

    // UID diubah menjadi nama file yang aman.
    final encodedUid = base64Url.encode(utf8.encode(uid)).replaceAll('=', '');

    // Mempertahankan ekstensi gambar.
    final dotIndex = value.lastIndexOf('.');
    final slashIndex = value.lastIndexOf(Platform.pathSeparator);

    final extension = dotIndex > slashIndex
        ? value.substring(dotIndex).toLowerCase()
        : '.jpg';

    final destinationPath =
        '${avatarDirectory.path}'
        '${Platform.pathSeparator}'
        '$encodedUid$extension';

    final destinationFile = File(destinationPath);

    // Salin file ke penyimpanan permanen.
    if (sourceFile.absolute.path != destinationFile.absolute.path) {
      if (await destinationFile.exists()) {
        await destinationFile.delete();
      }

      await sourceFile.copy(destinationFile.path);
    }

    // Simpan lokasi foto berdasarkan UID.
    await saveUserAvatarPath(uid, destinationFile.path);

    return destinationFile.path;
  }

  /// Menghapus foto profil untuk akun tertentu.
  Future<void> removeUserAvatar(String uid) async {
    final oldPath = getUserAvatar(uid);

    await _prefs.remove(_userAvatarKey(uid));

    if (oldPath == null) return;

    final lowerPath = oldPath.toLowerCase();

    // Tidak menghapus file yang berasal dari URL.
    if (lowerPath.startsWith('https://') || lowerPath.startsWith('http://')) {
      return;
    }

    final appDirectory = await getApplicationSupportDirectory();

    final avatarDirectory = Directory(
      '${appDirectory.path}'
      '${Platform.pathSeparator}'
      'profile_avatars',
    );

    final oldFile = File(oldPath);

    // Hanya menghapus file di folder avatar milik aplikasi.
    if (oldFile.existsSync() &&
        oldFile.parent.absolute.path == avatarDirectory.absolute.path) {
      await oldFile.delete();
    }
  }

  /// Menyimpan profil pengguna.
  /// Logout hanya menghapus sesi aktif, bukan foto per akun.
  Future<void> saveUser(UserProfile? user) async {
    if (user == null) {
      await _prefs.remove(_kUser);
      return;
    }

    await _prefs.setString(_kUser, jsonEncode(user.toJson()));

    final avatar = user.avatar;

    if (avatar != null && avatar.trim().isNotEmpty) {
      await saveUserAvatarPath(user.uid, avatar);
    }
  }

  // ============================================================
  // SLEEP SCHEDULES
  // ============================================================

  List<SleepSchedule> getSchedules(String uid) {
    final raw = _prefs.getString(_userScopedKey(_kSchedules, uid));

    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;

      return decoded
          .map((e) => SleepSchedule.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSchedules(String uid, List<SleepSchedule> schedules) async {
    await _prefs.setString(
      _userScopedKey(_kSchedules, uid),
      jsonEncode(schedules.map((e) => e.toJson()).toList()),
    );
  }

  // ============================================================
  // SLEEP HISTORY
  // ============================================================

  List<SleepRecord> getHistory(String uid) {
    final raw = _prefs.getString(_userScopedKey(_kHistory, uid));

    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;

      return decoded
          .map((e) => SleepRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHistory(String uid, List<SleepRecord> records) async {
    await _prefs.setString(
      _userScopedKey(_kHistory, uid),
      jsonEncode(records.map((e) => e.toJson()).toList()),
    );
  }

  // ============================================================
  // APP SETTINGS
  // ============================================================

  AppSettings getSettings() {
    final raw = _prefs.getString(_kSettings);

    if (raw == null || raw.isEmpty) {
      return const AppSettings();
    }

    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  // ============================================================
  // JAMENDO MUSIC CATALOG
  // ============================================================

  List<ItunesTrack> getItunesCatalog() {
    // Katalog musik sekarang dimuat dari Jamendo.
    // Tidak menggunakan katalog iTunes lama.
    return ItunesTrack.defaultCatalog();
  }

  /// Menghapus katalog iTunes lama saat migrasi ke Jamendo.
  /// Katalog Jamendo dimuat langsung dari API.
  Future<void> clearLegacyItunesCatalog() async {
    await _prefs.remove(_kItunesCatalog);
  }

  // ============================================================
  // ACTIVE SLEEP SESSION
  // ============================================================

  ActiveSleepSession? getActiveSession() {
    final raw = _prefs.getString(_kActiveSession);

    if (raw == null || raw.isEmpty) return null;

    try {
      final parsed = ActiveSleepSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      return parsed.active ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveSession(ActiveSleepSession? session) async {
    if (session == null || !session.active) {
      await _prefs.remove(_kActiveSession);
    } else {
      await _prefs.setString(_kActiveSession, jsonEncode(session.toJson()));
    }
  }

  // ============================================================
  // PENDING SLEEP SESSION (menunggu user membuka HP)
  // ============================================================

  PendingSleepSession? getPendingSleep() {
    final raw = _prefs.getString(_kPendingSleep);
    if (raw == null || raw.isEmpty) return null;
    try {
      return PendingSleepSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> savePendingSleep(PendingSleepSession? pending) async {
    if (pending == null) {
      await _prefs.remove(_kPendingSleep);
    } else {
      await _prefs.setString(_kPendingSleep, jsonEncode(pending.toJson()));
    }
  }

  // ============================================================
  // SLEEP NOTIFICATION HISTORY
  // ============================================================

  List<SleepNotificationLog> getNotificationLogs(String uid) {
    final raw = _prefs.getString(_userScopedKey(_kNotificationLogs, uid));

    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SleepNotificationLog.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveNotificationLogs(
    String uid,
    List<SleepNotificationLog> logs,
  ) async {
    await _prefs.setString(
      _userScopedKey(_kNotificationLogs, uid),
      jsonEncode(logs.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearNotificationLogs(String uid) async {
    await _prefs.remove(_userScopedKey(_kNotificationLogs, uid));
  }
}
