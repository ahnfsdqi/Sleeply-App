import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/itunes_track.dart';
import '../models/sleep_schedule.dart';
import '../models/wake_alarm_tone.dart';
import '../services/device_admin_service.dart';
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
    this._cache, {
    DeviceAdminService? deviceAdminService,
  })  : _deviceAdminService = deviceAdminService ?? DeviceAdminService(),
        _catalog = List<ItunesTrack>.from(_cache.getItunesCatalog());

  final FirestoreService _firestoreService;
  final ItunesService _itunesService;
  final NotificationService _notificationService;
  final LocalCacheService _cache;
  final DeviceAdminService _deviceAdminService;

  List<SleepSchedule> _schedules = [];
  List<ItunesTrack> _catalog;
  List<ItunesTrack>? _searchResults;

  bool _isLoading = false;
  bool _isSearchingMusic = false;

  String? _errorMessage;
  String? _musicSearchError;
  String? _activeUid;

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

    // Lima musik offline bawaan selalu dapat ditemukan meski katalog
    // Jamendo belum dimuat atau aplikasi sedang tanpa internet.
    final builtIn = ItunesTrack.findBuiltInById(id);
    if (builtIn != null) return builtIn;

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
    if (_activeUid != uid) {
      _schedules = [];
      _searchResults = null;
    }
    _activeUid = uid;
    _isLoading = true;
    _errorMessage = null;

    notifyListeners();

    try {
      // Memuat jadwal pengguna dari Firestore/kunci lokal milik UID ini.
      _schedules = await _firestoreService.fetchSchedules(uid);

      // Memuat katalog lokal (selalu berisi lagu offline bawaan).
      _catalog = List<ItunesTrack>.from(_cache.getItunesCatalog());

      // Sinkronisasi notifikasi untuk semua jadwal aktif.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );
      await _syncNativeBedtimeAlarms(settings);
    } catch (e) {
      _errorMessage = 'Gagal memuat jadwal tidur: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Membersihkan state memori jadwal sekaligus membatalkan jadwal/notifikasi
  /// akun sebelumnya saat logout atau ganti akun.
  Future<void> reset({AppSettings? settings}) async {
    _schedules = [];
    _searchResults = null;
    _errorMessage = null;
    _musicSearchError = null;
    _isLoading = false;
    _isSearchingMusic = false;
    _activeUid = null;
    try {
      await _notificationService.cancelAll();
    } catch (_) {
      // Abaikan bila layanan notifikasi belum siap.
    }
    try {
      await _deviceAdminService.syncSleepSchedules(
        const [],
        reminderMinutes: settings?.reminderMinutes ?? 15,
        notificationsEnabled: settings?.notifications ?? true,
        uid: null,
      );
    } catch (_) {
      // Abaikan bila native tidak tersedia.
    }
    notifyListeners();
  }

  /// Menjadwalkan ulang notifikasi & alarm native setelah pengaturan
  /// pengingat/alarm (reminderMinutes, repeatCount, snoozeMinutes, dsb.)
  /// diubah agar nilai baru langsung dipakai penjadwal.
  Future<bool> refreshScheduling(AppSettings settings) async {
    final synced = await _notificationService.syncSchedulesNotifications(
      schedules: _schedules,
      settings: settings,
    );
    await _syncNativeBedtimeAlarms(settings);
    if (synced && _schedules.any((schedule) => schedule.active)) {
      await _ensureExactAlarmPermission();
    }
    return synced;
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
      _activeUid = uid;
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
      if (stamped.active) {
        await _ensureExactAlarmPermission();
      }
      await _syncNativeBedtimeAlarms(settings);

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
      _activeUid = uid;
      await _firestoreService.upsertSchedule(uid, toggled);

      _schedules[index] = toggled;

      // Sinkronisasi notifikasi setelah status berubah.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );
      if (toggled.active) {
        await _ensureExactAlarmPermission();
      }
      await _syncNativeBedtimeAlarms(settings);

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
      _activeUid = uid;
      await _firestoreService.deleteSchedule(uid, scheduleId);

      _schedules.removeWhere((schedule) => schedule.id == scheduleId);

      // Jadwalkan ulang notifikasi setelah jadwal dihapus.
      await _notificationService.syncSchedulesNotifications(
        schedules: _schedules,
        settings: settings,
      );
      await _syncNativeBedtimeAlarms(settings);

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

    _isSearchingMusic = true;
    _musicSearchError = null;

    notifyListeners();

    try {
      // Mencari musik instrumental melalui Jamendo. Untuk query kosong,
      // service memuat rekomendasi Jamendo dan otomatis jatuh ke katalog
      // offline bawaan bila API gagal, terkena CORS, atau hasilnya kosong.
      var found = await _itunesService.searchSongs(trimmed);
      if (found.isEmpty) {
        found = ItunesTrack.builtInOfflineTracks;
      }

      _searchResults = List<ItunesTrack>.from(found);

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
    } catch (_) {
      // Jangan biarkan katalog kosong: tampilkan lima lagu offline bawaan.
      final fallback = List<ItunesTrack>.from(ItunesTrack.builtInOfflineTracks);
      _searchResults = fallback;
      for (final track in fallback) {
        final index = _catalog.indexWhere((item) => item.id == track.id);
        if (index >= 0) {
          _catalog[index] = track;
        } else {
          _catalog.add(track);
        }
      }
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
    if (track.isOffline) return track;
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

  /// Meminta izin alarm presisi agar AlarmManager.setAlarmClock dapat
  /// terpicu tepat pada detik ke-00 jam tidur yang disetel.
  Future<void> _ensureExactAlarmPermission() async {
    try {
      await _notificationService.requestExactAlarmPermissionIfNeeded();
    } catch (_) {
      // Jangan gagalkan penyimpanan jadwal bila izin tidak dapat diminta.
    }
  }

  /// Mengirim jadwal aktif ke Android agar AlarmManager dapat memicu Sleep Lock
  /// tepat saat waktu tidur tiba serta pengingat tepat `waktu_tidur -
  /// reminderMinutes`, termasuk ketika aplikasi sedang ditutup.
  Future<void> _syncNativeBedtimeAlarms(AppSettings settings) async {
    try {
      await _deviceAdminService.syncSleepSchedules(
        _schedules,
        reminderMinutes: settings.reminderMinutes,
        notificationsEnabled: settings.notifications,
        uid: _activeUid,
      );
    } catch (_) {
      // Platform non-Android atau channel belum siap tidak boleh
      // menggagalkan penyimpanan jadwal di Flutter.
    }
  }
}
