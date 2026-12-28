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
  ) : _catalog = List<ItunesTrack>.from(_cache.getItunesCatalog());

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

  // ============================================================
  // GETTERS
  // ============================================================

  List<SleepSchedule> get schedules => List.unmodifiable(_schedules);

  List<ItunesTrack> get displayedMusicTracks =>
      List.unmodifiable(_searchResults ?? _catalog);

  bool get isLoading => _isLoading;

  bool get isSearchingMusic => _isSearchingMusic;

  String? get errorMessage => _errorMessage;

  String? get musicSearchError => _musicSearchError;

  // ============================================================
  // ACTIVE SCHEDULE
  // ============================================================

  SleepSchedule? get activeSchedule {
    for (final schedule in _schedules) {
      if (schedule.active) {
        return schedule;
      }
    }

    return null;
  }

  // ============================================================
  // SLEEP MUSIC - JAMENDO
  // ============================================================

  /// Mencari lagu berdasarkan ID.
  ///
  /// Katalog Jamendo bisa kosong ketika aplikasi baru dibuka.
  /// Karena itu, jangan menggunakan _catalog.first sebagai fallback.
  ItunesTrack getTrackById(String id) {
    // Cari pada hasil pencarian terakhir.
    final searchResults = _searchResults;

    if (searchResults != null) {
      for (final track in searchResults) {
        if (track.id == id) {
          return track;
        }
      }
    }

    // Cari pada katalog yang tersedia di memori.
    for (final track in _catalog) {
      if (track.id == id) {
        return track;
      }
    }

    // Jika ID berasal dari jadwal lama atau katalog masih kosong,
    // gunakan placeholder agar halaman tidak mengalami crash.
    return ItunesTrack.placeholder(id: id);
  }

  WakeAlarmTone getWakeToneById(String id) {
    return WakeAlarmTone.byId(id);
  }

  ItunesTrack getActiveSleepTrack(AppSettings settings) {
    final id = activeSchedule?.sleepMusicId ?? settings.defaultSleepMusicId;

    return getTrackById(id);
  }

  WakeAlarmTone getActiveWakeTone(AppSettings settings) {
    final id = activeSchedule?.wakeMusicId ?? settings.defaultWakeAlarmId;

    return getWakeToneById(id);
  }

  // ============================================================
  // LOAD SCHEDULES
  // ============================================================

  Future<void> loadSchedules(String uid, AppSettings settings) async {
    _isLoading = true;
    _errorMessage = null;

    notifyListeners();

    try {
      // Memuat jadwal pengguna dari Firestore.
      _schedules = await _firestoreService.fetchSchedules(uid);

      // Memuat katalog lokal.
      // Katalog Jamendo tetap dapat kosong sampai pencarian dilakukan.
      _catalog = List<ItunesTrack>.from(_cache.getItunesCatalog());

      // Sinkronisasi notifikasi untuk semua jadwal aktif.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );
    } catch (e) {
      _errorMessage = 'Gagal memuat jadwal tidur: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ============================================================
  // SAVE SCHEDULE
  // ============================================================

  /// Menyimpan atau memperbarui jadwal.
  /// Mempertahankan validasi BB-01 dan pengecekan BB-03.
  Future<String?> saveSchedule({
    required String uid,
    required SleepSchedule schedule,
    required AppSettings settings,
  }) async {
    final labelError = SleepValidators.validateScheduleLabel(schedule.label);

    if (labelError != null) {
      return labelError;
    }

    final daysError = SleepValidators.validateScheduleDays(schedule.days);

    if (daysError != null) {
      return daysError;
    }

    final timeError = SleepValidators.validateScheduleTimes(
      schedule.bedtime,
      schedule.waketime,
    );

    if (timeError != null) {
      return timeError;
    }

    final conflict = SleepValidators.findConflictingSchedule(
      schedule,
      _schedules,
    );

    if (conflict != null) {
      return 'Jadwal bertabrakan dengan '
          '"${conflict.label}" '
          '(${conflict.bedtime} - ${conflict.waketime}).';
    }

    try {
      final stamped = schedule.copyWith(
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );

      // Simpan ke Firestore.
      await _firestoreService.upsertSchedule(uid, stamped);

      // Perbarui daftar jadwal lokal.
      final index = _schedules.indexWhere((item) => item.id == stamped.id);

      if (index >= 0) {
        _schedules[index] = stamped;
      } else {
        _schedules.insert(0, stamped);
      }

      // Perbarui notifikasi Android.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );

      notifyListeners();

      return null;
    } catch (e) {
      return 'Gagal menyimpan jadwal: $e';
    }
  }

  // ============================================================
  // TOGGLE SCHEDULE STATUS
  // ============================================================

  Future<String?> toggleScheduleStatus(
    String uid,
    String scheduleId,
    AppSettings settings,
  ) async {
    final index = _schedules.indexWhere(
      (schedule) => schedule.id == scheduleId,
    );

    if (index < 0) {
      return 'Jadwal tidak ditemukan.';
    }

    final toggled = _schedules[index].copyWith(
      active: !_schedules[index].active,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    // Periksa jadwal yang bertabrakan ketika akan diaktifkan.
    if (toggled.active) {
      final conflict = SleepValidators.findConflictingSchedule(
        toggled,
        _schedules,
      );

      if (conflict != null) {
        return 'Tidak dapat diaktifkan karena '
            'bertabrakan dengan "${conflict.label}".';
      }
    }

    try {
      await _firestoreService.upsertSchedule(uid, toggled);

      _schedules[index] = toggled;

      // Sinkronisasi notifikasi setelah status berubah.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );

      notifyListeners();

      return null;
    } catch (e) {
      return 'Gagal mengubah status jadwal: $e';
    }
  }

  // ============================================================
  // DELETE SCHEDULE
  // ============================================================

  Future<void> deleteSchedule(
    String uid,
    String scheduleId,
    AppSettings settings,
  ) async {
    try {
      await _firestoreService.deleteSchedule(uid, scheduleId);

      _schedules.removeWhere((schedule) => schedule.id == scheduleId);

      // Jadwalkan ulang notifikasi setelah jadwal dihapus.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );

      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal menghapus jadwal: $e';
      notifyListeners();

      rethrow;
    }
  }

  // ============================================================
  // SEARCH MUSIC - JAMENDO
  // ============================================================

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
      // Mencari musik instrumental melalui Jamendo.
      final found = await _itunesService.searchSongs(trimmed);

      _searchResults = found;

      // Masukkan hasil ke katalog sementara agar dapat ditemukan
      // kembali berdasarkan ID ketika jadwal memilih lagu.
      for (final track in found) {
        final index = _catalog.indexWhere((item) => item.id == track.id);

        if (index >= 0) {
          _catalog[index] = track;
        } else {
          _catalog.add(track);
        }
      }

      if (found.isEmpty) {
        _musicSearchError = 'Musik tidak ditemukan. Coba kata pencarian lain.';
      }
    } catch (e) {
      _musicSearchError =
          'Pencarian Jamendo gagal. '
          'Periksa koneksi internet dan coba kembali.';

      // Hapus hasil pencarian yang gagal.
      _searchResults = null;
    } finally {
      _isSearchingMusic = false;
      notifyListeners();
    }
  }

  // ============================================================
  // CLEAR MUSIC SEARCH
  // ============================================================

  void clearMusicSearch() {
    _searchResults = null;
    _musicSearchError = null;

    notifyListeners();
  }

  // ============================================================
  // TRACK METADATA
  // ============================================================

  Future<ItunesTrack> ensureTrackMetadata(ItunesTrack track) async {
    try {
      final enriched = await _itunesService.enrichTrack(track);

      // Perbarui katalog dalam memori.
      // Jangan mengosongkannya kembali dengan membaca cache kosong.
      final index = _catalog.indexWhere((item) => item.id == enriched.id);

      if (index >= 0) {
        _catalog[index] = enriched;
      } else {
        _catalog.add(enriched);
      }

      // Perbarui hasil pencarian jika lagu yang sama tersedia.
      final searchResults = _searchResults;

      if (searchResults != null) {
        final searchIndex = searchResults.indexWhere(
          (item) => item.id == enriched.id,
        );

        if (searchIndex >= 0) {
          searchResults[searchIndex] = enriched;
        }
      }

      notifyListeners();

      return enriched;
    } catch (_) {
      // Jika metadata gagal diambil, tetap gunakan data lagu
      // yang sudah dimiliki agar pilihan musik tidak menyebabkan crash.
      return track;
    }
  }
}
