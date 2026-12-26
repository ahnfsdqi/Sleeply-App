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
import 'report_provider.dart';

class SleepSessionProvider extends ChangeNotifier {
  SleepSessionProvider(
    this._cache,
    this._audioService,
    this._deviceAdminService,
    this._notificationService,
  );

  final LocalCacheService _cache;
  final SleepAudioService _audioService;
  final DeviceAdminService _deviceAdminService;
  final NotificationService _notificationService;

  ActiveSleepSession? _activeSession;
  bool _isSleepLockOpen = false;
  bool _isWakeAlarmOpen = false;
  int _activeWakeSnoozeMinutes = 5;

  DateTime? _snooze60ResumeAt;
  Timer? _ticker;
  Timer? _snooze60Timer;
  Timer? _wakeSnoozeTimer;
  String? _lastAutoTriggeredMinuteKey;

  int _mathA = 14;
  int _mathB = 8;
  int get mathAnswer => _mathA + _mathB;
  String get mathQuestion => '$_mathA + $_mathB = ?';

  ActiveSleepSession? get activeSession => _activeSession;
  bool get isSleepLockOpen => _isSleepLockOpen;
  bool get isWakeAlarmOpen => _isWakeAlarmOpen;
  int get activeWakeSnoozeMinutes => _activeWakeSnoozeMinutes;
  DateTime? get snooze60ResumeAt => _snooze60ResumeAt;

  void startTicker({
    required SleepSchedule? Function() getActiveSchedule,
    required AppSettings Function() getSettings,
    required bool Function() isAuthenticated,
    required void Function() onAutoSleepTriggered,
  }) {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
      if (!isAuthenticated() || _isSleepLockOpen || _isWakeAlarmOpen) return;

      final active = getActiveSchedule();
      if (active == null) return;

      final now = DateTime.now();
      final currentHM = DateFormatters.formatHHMM(now);
      final minuteKey = '${now.year}-${now.month}-${now.day}-$currentHM';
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

    _snooze60Timer?.cancel();
    _snooze60ResumeAt = null;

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

    _isWakeAlarmOpen = false;
    _isSleepLockOpen = true;
    notifyListeners();

    // Memicu penguncian layar fisik Android (DevicePolicyManager.lockNow()).
    await _deviceAdminService.lockNow();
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

  void generateNewMathChallenge() {
    final rng = Random();
    _mathA = rng.nextInt(14) + 7;
    _mathB = rng.nextInt(11) + 5;
  }

  /// BB-05 Kondisi A (< 60 menit): Tunda 60 menit (Lembur).
  Future<void> snoozeSleepSession60Minutes({
    required VoidCallback onResumeSleepLock,
  }) async {
    await _audioService.stopAll();
    await _cache.saveActiveSession(null);
    _activeSession = null;
    _isSleepLockOpen = false;

    _snooze60Timer?.cancel();
    _snooze60ResumeAt = DateTime.now().add(const Duration(minutes: 60));
    _snooze60Timer = Timer(const Duration(minutes: 60), () {
      _snooze60ResumeAt = null;
      onResumeSleepLock();
    });
    notifyListeners();
  }

  /// BB-05 Kondisi A (< 60 menit): Batalkan sesi (0j 0m, status Dibatalkan).
  Future<SleepRecord> cancelSessionZeroDuration({
    required String uid,
    required HistoryProvider historyProvider,
    required ReportProvider reportProvider,
  }) async {
    await _audioService.stopAll();
    await _cache.saveActiveSession(null);

    final now = DateTime.now();
    final effective = SleepValidators.getEffectiveSleepDate(now);
    final nowHM = DateFormatters.formatHHMM(now);
    final bedHM = _activeSession?.bedtime ?? nowHM;

    final record = SleepRecord(
      id: 'hist-${now.millisecondsSinceEpoch}',
      timestamp: effective.millisecondsSinceEpoch,
      dateLabel: DateFormatters.formatRecordDateLabel(effective),
      shortDay: DateFormatters.shortWeekday(effective),
      bedtime: bedHM,
      waketime: nowHM,
      durationHours: 0.0,
      durationLabel: '0j 0m',
      cancelled: true,
    );

    await historyProvider.addRecord(uid, record);
    reportProvider.addLocalRecord(record);

    _activeSession = null;
    _isSleepLockOpen = false;
    notifyListeners();
    return record;
  }

  /// BB-11 Kondisi B (>= 60 menit): Simpan durasi nyata atau koreksi jam mulai.
  Future<SleepRecord> saveEarlyWakeSession({
    required String uid,
    required HistoryProvider historyProvider,
    required ReportProvider reportProvider,
    String? correctedStartHHMM,
  }) async {
    await _audioService.stopAll();
    await _cache.saveActiveSession(null);

    final now = DateTime.now();
    final effective = SleepValidators.getEffectiveSleepDate(now);
    final nowHM = DateFormatters.formatHHMM(now);
    final startHM = correctedStartHHMM ?? _activeSession?.bedtime ?? '22:30';
    final totalMins = correctedStartHHMM != null
        ? SleepValidators.calculateMinutesBetweenTimes(correctedStartHHMM, nowHM)
        : max(60, elapsedMinutes);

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

  Future<void> snoozeWakeAlarm({
    required VoidCallback onSnoozeExpired,
  }) async {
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
    await _cache.saveActiveSession(null);

    final now = DateTime.now();
    final refStart = _activeSession != null
        ? DateTime.fromMillisecondsSinceEpoch(_activeSession!.startTimeMs)
        : now.subtract(const Duration(hours: 7));
    final effective = SleepValidators.getEffectiveSleepDate(refStart);

    final bedtime = _activeSession?.bedtime ?? activeSchedule?.bedtime ?? '22:30';
    final waketime = activeSchedule?.waketime ?? DateFormatters.formatHHMM(now);
    final totalMins = SleepValidators.calculateMinutesBetweenTimes(bedtime, waketime);

    final record = SleepRecord(
      id: 'hist-${now.millisecondsSinceEpoch}',
      timestamp: effective.millisecondsSinceEpoch,
      dateLabel: DateFormatters.formatRecordDateLabel(effective),
      shortDay: DateFormatters.shortWeekday(effective),
      bedtime: bedtime,
      waketime: waketime,
      durationHours: double.parse((totalMins / 60.0).toStringAsFixed(4)),
      durationLabel: DateFormatters.formatDurationLabel(totalMins),
      cancelled: false,
    );

    await historyProvider.addRecord(uid, record);
    reportProvider.addLocalRecord(record);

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
