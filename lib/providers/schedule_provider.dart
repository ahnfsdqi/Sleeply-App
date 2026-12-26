import 'package:flutter/foundation.dart';
import '../models/app_settings.dart';
import '../models/itunes_track.dart';
import '../models/sleep_schedule.dart';
import '../models/wake_alarm_tone.dart';
import '../services/firestore_service.dart';
import '../services/itunes_service.dart';
import '../services/local_cache_service.dart';
import '../services/notification_service.dart';
import '../utils/sleep_validators.dart';

class ScheduleProvider extends ChangeNotifier {
  ScheduleProvider(
    this._firestoreService,
    this._itunesService,
    this._notificationService,
    this._cache,
  ) : _catalog = _cache.getItunesCatalog();

  final FirestoreService _firestoreService;
  final ItunesService _itunesService;
  final NotificationService _notificationService;
  final LocalCacheService _cache;

  List<SleepSchedule> _schedules = [];
  List<ItunesTrack> _catalog;
  List<ItunesTrack>? _searchResults;
  bool _isLoading = false;
  bool _isSearchingMusic = false;
  String? _errorMessage;
  String? _musicSearchError;

  List<SleepSchedule> get schedules => List.unmodifiable(_schedules);
  List<ItunesTrack> get displayedMusicTracks =>
      List.unmodifiable(_searchResults ?? _catalog);
  bool get isLoading => _isLoading;
  bool get isSearchingMusic => _isSearchingMusic;
  String? get errorMessage => _errorMessage;
  String? get musicSearchError => _musicSearchError;

  SleepSchedule? get activeSchedule {
    for (final s in _schedules) {
      if (s.active) return s;
    }
    return null;
  }

  ItunesTrack getTrackById(String id) {
    final fromSearch = _searchResults?.where((t) => t.id == id).firstOrNull;
    if (fromSearch != null) return fromSearch;
    return _catalog.firstWhere(
      (t) => t.id == id,
      orElse: () => _catalog.first,
    );
  }

  WakeAlarmTone getWakeToneById(String id) => WakeAlarmTone.byId(id);

  ItunesTrack getActiveSleepTrack(AppSettings settings) {
    final id = activeSchedule?.sleepMusicId ?? settings.defaultSleepMusicId;
    return getTrackById(id);
  }

  WakeAlarmTone getActiveWakeTone(AppSettings settings) {
    final id = activeSchedule?.wakeMusicId ?? settings.defaultWakeAlarmId;
    return getWakeToneById(id);
  }

  Future<void> loadSchedules(String uid, AppSettings settings) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _schedules = await _firestoreService.fetchSchedules(uid);
      _catalog = _cache.getItunesCatalog();
      await _notificationService.syncScheduleNotifications(
        activeSchedule: activeSchedule,
        settings: settings,
      );
    } catch (e) {
      _errorMessage = 'Gagal memuat jadwal tidur: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Menyimpan atau memperbarui jadwal dengan validasi BB-01 dan cek tabrakan BB-03.
  Future<String?> saveSchedule({
    required String uid,
    required SleepSchedule schedule,
    required AppSettings settings,
  }) async {
    final labelErr = SleepValidators.validateScheduleLabel(schedule.label);
    if (labelErr != null) return labelErr;

    final daysErr = SleepValidators.validateScheduleDays(schedule.days);
    if (daysErr != null) return daysErr;

    final timeErr = SleepValidators.validateScheduleTimes(
      schedule.bedtime,
      schedule.waketime,
    );
    if (timeErr != null) return timeErr;

    final conflict =
        SleepValidators.findConflictingSchedule(schedule, _schedules);
    if (conflict != null) {
      return 'Jadwal bertabrakan dengan "${conflict.label}" (${conflict.bedtime} - ${conflict.waketime}).';
    }

    try {
      final stamped = schedule.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await _firestoreService.upsertSchedule(uid, stamped);
      final idx = _schedules.indexWhere((s) => s.id == stamped.id);
      if (idx >= 0) {
        _schedules[idx] = stamped;
      } else {
        _schedules.insert(0, stamped);
      }
      await _notificationService.syncScheduleNotifications(
        activeSchedule: activeSchedule,
        settings: settings,
      );
      notifyListeners();
      return null;
    } catch (e) {
      return 'Gagal menyimpan jadwal: $e';
    }
  }

  Future<String?> toggleScheduleStatus(
    String uid,
    String scheduleId,
    AppSettings settings,
  ) async {
    final idx = _schedules.indexWhere((s) => s.id == scheduleId);
    if (idx < 0) return 'Jadwal tidak ditemukan.';

    final toggled = _schedules[idx].copyWith(
      active: !_schedules[idx].active,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    if (toggled.active) {
      final conflict =
          SleepValidators.findConflictingSchedule(toggled, _schedules);
      if (conflict != null) {
        return 'Tidak dapat diaktifkan karena bertabrakan dengan "${conflict.label}".';
      }
    }

    await _firestoreService.upsertSchedule(uid, toggled);
    _schedules[idx] = toggled;
    await _notificationService.syncScheduleNotifications(
      activeSchedule: activeSchedule,
      settings: settings,
    );
    notifyListeners();
    return null;
  }

  Future<void> deleteSchedule(
    String uid,
    String scheduleId,
    AppSettings settings,
  ) async {
    await _firestoreService.deleteSchedule(uid, scheduleId);
    _schedules.removeWhere((s) => s.id == scheduleId);
    await _notificationService.syncScheduleNotifications(
      activeSchedule: activeSchedule,
      settings: settings,
    );
    notifyListeners();
  }

  Future<void> searchItunesSongs(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _searchResults = null;
      _musicSearchError = null;
      notifyListeners();
      return;
    }

    _isSearchingMusic = true;
    _musicSearchError = null;
    notifyListeners();
    try {
      final found = await _itunesService.searchSongs(trimmed);
      _searchResults = found;
      for (final track in found) {
        if (!_catalog.any((c) => c.id == track.id)) {
          _catalog.add(track);
        }
      }
    } catch (_) {
      _musicSearchError =
          'Pencarian iTunes offline atau timeout. Menampilkan katalog lokal.';
      _searchResults = null;
    } finally {
      _isSearchingMusic = false;
      notifyListeners();
    }
  }

  void clearMusicSearch() {
    _searchResults = null;
    _musicSearchError = null;
    notifyListeners();
  }

  Future<ItunesTrack> ensureTrackMetadata(ItunesTrack track) async {
    final enriched = await _itunesService.enrichTrack(track);
    _catalog = _cache.getItunesCatalog();
    notifyListeners();
    return enriched;
  }
}
