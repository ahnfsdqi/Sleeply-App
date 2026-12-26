import 'dart:convert';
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
  static const _kSchedules = 'sleeply_schedules_v1';
  static const _kHistory = 'sleeply_history_v1';
  static const _kSettings = 'sleeply_settings_v1';
  static const _kItunesCatalog = 'sleeply_itunes_catalog_v1';
  static const _kActiveSession = 'sleeply_active_sleep_session_v1';

  static Future<LocalCacheService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalCacheService(prefs);
  }

  bool getOnboarded() => _prefs.getBool(_kOnboarded) ?? false;

  Future<void> setOnboarded(bool value) async {
    await _prefs.setBool(_kOnboarded, value);
  }

  UserProfile? getUser() {
    final raw = _prefs.getString(_kUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveUser(UserProfile? user) async {
    if (user == null) {
      await _prefs.remove(_kUser);
    } else {
      await _prefs.setString(_kUser, jsonEncode(user.toJson()));
    }
  }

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

  AppSettings getSettings() {
    final raw = _prefs.getString(_kSettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  List<ItunesTrack> getItunesCatalog() {
    final raw = _prefs.getString(_kItunesCatalog);
    final base = ItunesTrack.defaultCatalog();
    if (raw == null || raw.isEmpty) return base;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final cachedList = decoded
          .map((e) => ItunesTrack.fromJson(e as Map<String, dynamic>))
          .toList();
      return base.map((item) {
        final match = cachedList.where((c) => c.id == item.id).firstOrNull;
        if (match == null) return item;
        return item.copyWith(
          artworkUrl100: match.artworkUrl100,
          previewUrl: match.previewUrl,
        );
      }).toList();
    } catch (_) {
      return base;
    }
  }

  Future<void> saveItunesCatalog(List<ItunesTrack> catalog) async {
    await _prefs.setString(
      _kItunesCatalog,
      jsonEncode(catalog.map((e) => e.toJson()).toList()),
    );
  }

  ActiveSleepSession? getActiveSession() {
    final raw = _prefs.getString(_kActiveSession);
    if (raw == null || raw.isEmpty) return null;
    try {
      final parsed =
          ActiveSleepSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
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
