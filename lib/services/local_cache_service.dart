import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/active_sleep_session.dart';
import '../models/app_settings.dart';
import '../models/itunes_track.dart';
import '../models/sleep_record.dart';
import '../models/sleep_schedule.dart';
import '../models/user_profile.dart';
import '../utils/date_formatters.dart';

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

  List<SleepSchedule> getSchedules() {
    final raw = _prefs.getString(_kSchedules);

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

  Future<void> saveSchedules(List<SleepSchedule> schedules) async {
    await _prefs.setString(
      _kSchedules,
      jsonEncode(schedules.map((e) => e.toJson()).toList()),
    );
  }

  // ============================================================
  // SLEEP HISTORY
  // ============================================================

  List<SleepRecord> getHistory() {
    final raw = _prefs.getString(_kHistory);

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

  Future<void> saveHistory(List<SleepRecord> records) async {
    await _prefs.setString(
      _kHistory,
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

  Future<void> saveItunesCatalog(List<ItunesTrack> catalog) async {
    // URL streaming dan katalog Jamendo tidak disimpan
    // untuk penggunaan offline.
    await _prefs.remove(_kItunesCatalog);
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
  // SEED SLEEP HISTORY
  // ============================================================

  static List<SleepRecord> generateSeedHistory() {
    const baseDurations = [
      7 + 40 / 60,
      8.0,
      6 + 40 / 60,
      8.25,
      7.5,
      8.5,
      7 + 40 / 60,
      6.5,
      7.8,
      8.1,
      7.0,
      7.6,
      8.3,
      6.9,
      7.4,
      8.0,
      7.2,
      7.9,
      6.8,
      8.4,
      7.5,
      7.1,
    ];

    const bedtimes = [
      '22:30',
      '22:15',
      '23:00',
      '22:00',
      '22:40',
      '22:30',
      '22:45',
    ];

    final now = DateTime.now();
    final records = <SleepRecord>[];

    for (var i = 0; i < baseDurations.length; i++) {
      final date = now.subtract(Duration(days: i + 1));

      final dur = baseDurations[i];
      final totalMins = (dur * 60).round();
      final bed = bedtimes[i % bedtimes.length];

      final parts = bed.split(':').map(int.parse).toList();

      final wakeTotal = (parts[0] * 60 + parts[1] + totalMins) % (24 * 60);

      final wh = (wakeTotal ~/ 60).toString().padLeft(2, '0');

      final wm = (wakeTotal % 60).toString().padLeft(2, '0');

      records.add(
        SleepRecord(
          id: 'hist-${i + 1}',
          timestamp: date.millisecondsSinceEpoch,
          dateLabel: DateFormatters.formatRecordDateLabel(date),
          shortDay: DateFormatters.shortWeekday(date),
          bedtime: bed,
          waketime: '$wh:$wm',
          durationHours: double.parse(dur.toStringAsFixed(4)),
          durationLabel: DateFormatters.formatDurationLabel(totalMins),
        ),
      );
    }

    return records;
  }
}
