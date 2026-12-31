import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/active_sleep_session.dart';
import '../models/app_settings.dart';
import '../models/sleep_record.dart';
import '../models/sleep_schedule.dart';
import '../models/wake_alarm_tone.dart';
import '../services/audio_service.dart';
import '../services/device_admin_service.dart';
import '../services/local_cache_service.dart';
import '../services/notification_service.dart';
import '../utils/date_formatters.dart';
import '../utils/sleep_validators.dart';
import 'history_provider.dart';
import 'notification_log_provider.dart';
import 'report_provider.dart';

class SleepSessionProvider extends ChangeNotifier {
  SleepSessionProvider(
    this._cache,
    this._audioService,
    this._deviceAdminService,
    this._notificationService, {
    NotificationLogProvider? notificationLogs,
  }) : _notificationLogs = notificationLogs ?? NotificationLogProvider(_cache);

  final LocalCacheService _cache;
  final SleepAudioService _audioService;
  final DeviceAdminService _deviceAdminService;
  final NotificationService _notificationService;
  final NotificationLogProvider _notificationLogs;

  ActiveSleepSession? _activeSession;
  bool _isSleepLockOpen = false;
  bool _isWakeAlarmOpen = false;
  int _activeWakeSnoozeMinutes = 5;

  DateTime? _snooze60ResumeAt;
  Timer? _ticker;
  Timer? _snooze60Timer;
  Timer? _wakeSnoozeTimer;
  String? _lastAutoTriggeredMinuteKey;
  String? _lastObservedMinuteKey;

  int _mathA = 18;
  int _mathB = 4;
  int _mathC = 27;
  bool _mathUsePlus = true;
  int get mathAnswer =>
      _mathUsePlus ? _mathA * _mathB + _mathC : _mathA * _mathB - _mathC;
  String get mathQuestion =>
      '$_mathA × $_mathB ${_mathUsePlus ? '+' : '−'} $_mathC = ?';

  ActiveSleepSession? get activeSession => _activeSession;
  bool get isSleepLockOpen => _isSleepLockOpen;
  int get activeWakeSnoozeMinutes => _activeWakeSnoozeMinutes;

  void startTicker({
    required SleepSchedule? Function() getActiveSchedule,
    required AppSettings Function() getSettings,
    required bool Function() isAuthenticated,
    required void Function() onAutoSleepTriggered,
  }) {
    _ticker?.cancel();
    final startedAt = DateTime.now();
    // Mulai dari menit saat ticker dibuat agar jadwal yang jam mulainya sudah
    // lewat (atau baru saja disimpan pada menit berjalan) tidak langsung
    // memicu Sleep Lock. Pemicu hanya terjadi saat menit berganti ke jam tidur.
    _lastObservedMinuteKey =
        '${startedAt.year}-${startedAt.month}-'
        '${startedAt.day}-${DateFormatters.formatHHMM(startedAt)}';
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();

      final now = DateTime.now();
      final currentHM = DateFormatters.formatHHMM(now);
      final minuteKey = '${now.year}-${now.month}-${now.day}-$currentHM';
      if (_lastObservedMinuteKey == minuteKey) return;
      _lastObservedMinuteKey = minuteKey;

      if (!isAuthenticated() || _isSleepLockOpen || _isWakeAlarmOpen) return;

      final active = getActiveSchedule();
      if (active == null) return;

      final dayLabel = SleepSchedule.allDays[(now.weekday - 1).clamp(0, 6)];
      if (!active.days.contains(dayLabel)) return;

      if (currentHM == active.bedtime &&
          _lastAutoTriggeredMinuteKey != minuteKey) {
        _lastAutoTriggeredMinuteKey = minuteKey;
        if (getSettings().deviceAdmin) {
          onAutoSleepTriggered();
        }
      }
    });
  }

  ActiveSleepSession? getSavedSessionForRecovery() {
    return _cache.getActiveSession();
  }

  /// BB-08: Pastikan izin Device Administrator aktif sebelum mengunci layar.
  Future<bool> enterSleepLock({
    required SleepSchedule? activeSchedule,
    required AppSettings settings,
    required Future<bool> Function() onRequestAdminPermission,
    DateTime? recoveredStartTime,
  }) async {
    if (!settings.deviceAdmin) {
      final granted = await onRequestAdminPermission();
      if (!granted) return false;
    }

    // Izin tampil di atas aplikasi lain membantu Android membawa kembali
    // layar Sleep Well ke foreground setelah HP dibuka kuncinya.
    if (!await _deviceAdminService.isOverlayPermissionGranted()) {
      await _deviceAdminService.requestOverlayPermission();
    }

    _snooze60Timer?.cancel();
    _snooze60ResumeAt = null;

    final hadSavedSession = _cache.getActiveSession() != null;
    final startMs =
        recoveredStartTime?.millisecondsSinceEpoch ??
        DateTime.now().millisecondsSinceEpoch;
    final bedtime = activeSchedule?.bedtime ?? '22:30';
    final waketime = activeSchedule?.waketime ?? '05:30';

    _activeSession = ActiveSleepSession(
      active: true,
      startTimeMs: startMs,
      bedtime: bedtime,
      waketime: waketime,
      scheduleId: activeSchedule?.id,
    );
    await _cache.saveActiveSession(_activeSession);

    if (!hadSavedSession) {
      await _notificationLogs.logSleepLockOn(
        startTime: DateTime.fromMillisecondsSinceEpoch(startMs),
      );
    }

    _isWakeAlarmOpen = false;
    _isSleepLockOpen = true;
    notifyListeners();

    // Aktifkan penjaga layar kunci native. Jangan panggil lockNow(): Sleep
    // Lock menimpa layar aktif dengan SleepLockScreen tanpa mematikan layar.
    await _deviceAdminService.setSleepLockActive(true);
    return true;
  }

  int get elapsedMinutes {
    final startMs = _activeSession?.startTimeMs;
    if (startMs == null) return 0;
    return max(
      0,
      ((DateTime.now().millisecondsSinceEpoch - startMs) / 60000).floor(),
    );
  }

  DateTime _sessionStartTime(DateTime fallback) {
    final startMs = _activeSession?.startTimeMs;
    return startMs == null
        ? fallback
        : DateTime.fromMillisecondsSinceEpoch(startMs);
  }

  int _actualMinutesBetween(DateTime start, DateTime end) {
    return max(0, end.difference(start).inMinutes);
  }

  void generateNewMathChallenge() {
    final rng = Random();
    // Tingkat kesulitan menengah: perkalian dua digit kecil dikombinasikan
    // dengan penjumlahan atau pengurangan (contoh: 18 × 4 + 27 = ?).
    _mathA = rng.nextInt(14) + 11; // 11..24
    _mathB = rng.nextInt(7) + 3; // 3..9
    _mathC = rng.nextInt(41) + 10; // 10..50
    _mathUsePlus = rng.nextBool();
    if (!_mathUsePlus && _mathA * _mathB - _mathC < 0) {
      _mathUsePlus = true;
    }
  }

  /// BB-05 Kondisi A (< 60 menit): Tunda 60 menit (Lembur).
  Future<void> snoozeSleepSession60Minutes({
    required VoidCallback onResumeSleepLock,
  }) async {
    final now = DateTime.now();
    final hadSession = _activeSession != null;
    final totalMins = _actualMinutesBetween(_sessionStartTime(now), now);

    await _audioService.stopAll();
    await _deviceAdminService.setSleepLockActive(false);
    await _cache.saveActiveSession(null);
    _activeSession = null;
    _isSleepLockOpen = false;

    if (hadSession) {
      await _notificationLogs.logSleepLockCancelled(
        durationMinutes: totalMins,
        recordedAsSleep: false,
        finishedAt: now,
        customMessage:
            'Sesi Sleep Lock ditunda 60 menit (${DateFormatters.formatMinsToHM(totalMins)} • tidak dicatat sebagai tidur)',
      );
    }

    _snooze60Timer?.cancel();
    _snooze60ResumeAt = DateTime.now().add(const Duration(minutes: 60));
    _snooze60Timer = Timer(const Duration(minutes: 60), () {
      _snooze60ResumeAt = null;
      onResumeSleepLock();
    });
    notifyListeners();
  }

  /// Membatalkan sesi lebih awal dengan durasi aktual sejak Sleep Lock dimulai.
  /// Sesi di bawah 15 menit tidak disimpan sebagai catatan tidur.
  Future<SleepRecord?> cancelSessionWithActualDuration({
    required String uid,
    required HistoryProvider historyProvider,
    required ReportProvider reportProvider,
  }) async {
    await _audioService.stopAll();
    await _deviceAdminService.setSleepLockActive(false);
    await _cache.saveActiveSession(null);

    final now = DateTime.now();
    final startTime = _sessionStartTime(now);
    final totalMins = _actualMinutesBetween(startTime, now);
    final recordable = SleepValidators.isRecordableSleepSession(totalMins);

    SleepRecord? record;
    if (recordable) {
      final effective = SleepValidators.getEffectiveSleepDate(startTime);
      record = SleepRecord(
        id: 'hist-${now.millisecondsSinceEpoch}',
        timestamp: effective.millisecondsSinceEpoch,
        dateLabel: DateFormatters.formatRecordDateLabel(effective),
        shortDay: DateFormatters.shortWeekday(effective),
        bedtime: DateFormatters.formatHHMM(startTime),
        waketime: DateFormatters.formatHHMM(now),
        durationHours: double.parse((totalMins / 60.0).toStringAsFixed(4)),
        durationLabel: DateFormatters.formatMinsToHM(totalMins),
        cancelled: true,
      );

      await historyProvider.addRecord(uid, record);
      reportProvider.addLocalRecord(record);
    }

    await _notificationLogs.logSleepLockCancelled(
      durationMinutes: totalMins,
      recordedAsSleep: recordable,
      finishedAt: now,
    );

    _activeSession = null;
    _isSleepLockOpen = false;
    notifyListeners();
    return record;
  }

  /// Mengakhiri sesi lebih awal dengan durasi aktual atau koreksi jam mulai.
  Future<SleepRecord> saveEarlyWakeSession({
    required String uid,
    required HistoryProvider historyProvider,
    required ReportProvider reportProvider,
    String? correctedStartHHMM,
  }) async {
    await _audioService.stopAll();
    await _deviceAdminService.setSleepLockActive(false);
    await _cache.saveActiveSession(null);

    final now = DateTime.now();
    final startTime = _sessionStartTime(now);
    final nowHM = DateFormatters.formatHHMM(now);
    final startHM = correctedStartHHMM ?? DateFormatters.formatHHMM(startTime);
    final totalMins = correctedStartHHMM != null
        ? SleepValidators.calculateMinutesBetweenTimes(
            correctedStartHHMM,
            nowHM,
          )
        : _actualMinutesBetween(startTime, now);
    final effective = SleepValidators.getEffectiveSleepDate(startTime);

    final record = SleepRecord(
      id: 'hist-${now.millisecondsSinceEpoch}',
      timestamp: effective.millisecondsSinceEpoch,
      dateLabel: DateFormatters.formatRecordDateLabel(effective),
      shortDay: DateFormatters.shortWeekday(effective),
      bedtime: startHM,
      waketime: nowHM,
      durationHours: double.parse((totalMins / 60.0).toStringAsFixed(4)),
      durationLabel: DateFormatters.formatMinsToHM(totalMins),
      cancelled: false,
    );

    await historyProvider.addRecord(uid, record);
    reportProvider.addLocalRecord(record);
    await _notificationLogs.logSleepLockCompleted(
      durationMinutes: totalMins,
      finishedAt: now,
    );

    _activeSession = null;
    _isSleepLockOpen = false;
    notifyListeners();
    return record;
  }

  Future<void> triggerWakeAlarm({
    required AppSettings settings,
    required SleepSchedule? activeSchedule,
    required VoidCallback onAutoStoppedUnattended,
  }) async {
    await _deviceAdminService.setSleepLockActive(false);
    await _cache.saveActiveSession(null);
    _isSleepLockOpen = false;
    _isWakeAlarmOpen = true;
    _activeWakeSnoozeMinutes = settings.snoozeMinutes;
    notifyListeners();

    if (settings.wakeAlarmEnabled) {
      final tone = WakeAlarmTone.byId(
        activeSchedule?.wakeMusicId ?? settings.defaultWakeAlarmId,
      );
      await _audioService.playWakeAlarm(
        tone,
        context: 'wake-alarm',
        loop: true,
        repeatCount: settings.repeatCount,
        onAutoStopUnattended: () {
          _isWakeAlarmOpen = false;
          notifyListeners();
          onAutoStoppedUnattended();
        },
      );
    } else {
      await _audioService.stopAll();
    }
  }

  void adjustActiveWakeSnooze(int delta) {
    _activeWakeSnoozeMinutes = (_activeWakeSnoozeMinutes + delta).clamp(1, 60);
    notifyListeners();
  }

  Future<void> snoozeWakeAlarm({required VoidCallback onSnoozeExpired}) async {
    await _audioService.stopAll();
    _isWakeAlarmOpen = false;
    _wakeSnoozeTimer?.cancel();
    await _notificationService.scheduleSnoozeAlarm(_activeWakeSnoozeMinutes);
    _wakeSnoozeTimer = Timer(
      Duration(minutes: _activeWakeSnoozeMinutes),
      onSnoozeExpired,
    );
    notifyListeners();
  }

  Future<SleepRecord> dismissWakeAlarmAndSave({
    required String uid,
    required HistoryProvider historyProvider,
    required ReportProvider reportProvider,
    SleepSchedule? activeSchedule,
  }) async {
    _wakeSnoozeTimer?.cancel();
    await _audioService.stopAll();
    await _deviceAdminService.setSleepLockActive(false);
    await _cache.saveActiveSession(null);

    final now = DateTime.now();
    final startTime = _sessionStartTime(now);
    final totalMins = _actualMinutesBetween(startTime, now);
    final effective = SleepValidators.getEffectiveSleepDate(startTime);

    final record = SleepRecord(
      id: 'hist-${now.millisecondsSinceEpoch}',
      timestamp: effective.millisecondsSinceEpoch,
      dateLabel: DateFormatters.formatRecordDateLabel(effective),
      shortDay: DateFormatters.shortWeekday(effective),
      bedtime: DateFormatters.formatHHMM(startTime),
      waketime: DateFormatters.formatHHMM(now),
      durationHours: double.parse((totalMins / 60.0).toStringAsFixed(4)),
      durationLabel: DateFormatters.formatMinsToHM(totalMins),
      cancelled: false,
    );

    await historyProvider.addRecord(uid, record);
    reportProvider.addLocalRecord(record);
    await _notificationLogs.logSleepLockCompleted(
      durationMinutes: totalMins,
      finishedAt: now,
    );

    _activeSession = null;
    _isWakeAlarmOpen = false;
    notifyListeners();
    return record;
  }

  String countdownText(SleepSchedule? activeSchedule) {
    if (_snooze60ResumeAt != null) {
      final remSec = max(
        0,
        _snooze60ResumeAt!.difference(DateTime.now()).inSeconds,
      );
      final mm = (remSec ~/ 60).toString().padLeft(2, '0');
      final ss = (remSec % 60).toString().padLeft(2, '0');
      return 'Ditunda (Lembur) - Aktif lagi dalam ${mm}m ${ss}d';
    }
    if (activeSchedule == null) {
      return 'Jadwal tidur sedang nonaktif';
    }
    final parts = activeSchedule.bedtime.split(':').map(int.parse).toList();
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, parts[0], parts[1]);
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    final diffSec = target.difference(now).inSeconds;
    final hrs = (diffSec ~/ 3600).toString().padLeft(2, '0');
    final mins = ((diffSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (diffSec % 60).toString().padLeft(2, '0');
    return 'Otomatis aktif dalam ${hrs}j ${mins}m ${secs}d';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _snooze60Timer?.cancel();
    _wakeSnoozeTimer?.cancel();
    super.dispose();
  }
}
