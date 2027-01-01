import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/active_sleep_session.dart';
import '../models/app_settings.dart';
import '../models/pending_sleep_session.dart';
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
  PendingSleepSession? _pendingSleep;
  bool _isSleepLockOpen = false;
  bool _isWakeAlarmOpen = false;
  bool _isWakeSummaryOpen = false;
  int _activeWakeSnoozeMinutes = 5;
  int? _activeWakeLimitMs;
  bool _wakeArrivalNotified = false;
  bool _wakeTimeHandled = false;
  bool _wakeAlarmStarted = false;
  bool _wakeAlarmDismissed = false;
  SleepRecord? _lastWakeRecord;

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
  PendingSleepSession? get pendingSleep => _pendingSleep;
  bool get hasPendingSleep =>
      _pendingSleep != null || _cache.getPendingSleep() != null;
  bool get isSleepLockOpen => _isSleepLockOpen;
  bool get isWakeAlarmOpen => _isWakeAlarmOpen;
  bool get isWakeSummaryOpen => _isWakeSummaryOpen;
  SleepRecord? get lastWakeRecord => _lastWakeRecord;
  int get activeWakeSnoozeMinutes => _activeWakeSnoozeMinutes;

  DateTime? _wakeTargetFor(ActiveSleepSession session) {
    final parts = session.waketime.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0].trim());
    final minute = int.tryParse(parts[1].trim());
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;

    final start = DateTime.fromMillisecondsSinceEpoch(session.startTimeMs);
    var target = DateTime(
      start.year,
      start.month,
      start.day,
      hour,
      minute,
      0,
      0,
    );
    if (!target.isAfter(start)) {
      target = target.add(const Duration(days: 1));
    }
    return target;
  }

  /// Batas akhir alarm boleh berbunyi:
  /// `wakeTarget + repeatCount * snoozeInterval`.
  /// `null` berarti tanpa batas (repeat "Terus menerus").
  int? _wakeLimitMsFor(DateTime wakeTarget, AppSettings settings) {
    if (settings.repeatCount == 'forever') return null;
    final count = int.tryParse(settings.repeatCount) ?? 3;
    final snoozeMinutes = settings.snoozeMinutes < 1
        ? 1
        : settings.snoozeMinutes;
    return wakeTarget.millisecondsSinceEpoch +
        count * snoozeMinutes * 60 * 1000;
  }

  void _setActiveWakeMeta(PendingSleepSession pending) {
    _activeWakeLimitMs = pending.wakeLimitMs;
  }

  PendingSleepSession? _pendingFromNativeInfo(
    Map<String, dynamic> info, {
    DateTime? fallbackNow,
  }) {
    final startMs = (info['startTimeMs'] as num?)?.toInt() ?? 0;
    if (startMs <= 0) return null;
    final now = fallbackNow ?? DateTime.now();
    final targetMs =
        (info['wakeTargetMs'] as num?)?.toInt() ??
        now.millisecondsSinceEpoch;
    final limitRaw = (info['wakeLimitMs'] as num?)?.toInt();
    final start = DateTime.fromMillisecondsSinceEpoch(startMs);
    return PendingSleepSession(
      startTimeMs: startMs,
      bedtime:
          (info['bedtime'] as String?) ?? DateFormatters.formatHHMM(start),
      waketime:
          (info['waketime'] as String?) ??
          DateFormatters.formatHHMM(DateTime.fromMillisecondsSinceEpoch(targetMs)),
      wakeTargetMs: targetMs,
      wakeLimitMs: (limitRaw == null || limitRaw <= 0) ? null : limitRaw,
      scheduleId: info['scheduleId'] as String?,
    );
  }

  SleepRecord _buildRecord(DateTime start, DateTime end, int totalMins) {
    final effective = SleepValidators.getEffectiveSleepDate(start);
    return SleepRecord(
      id: 'hist-${end.millisecondsSinceEpoch}',
      // Simpan waktu mulai apa adanya; tanggal efektif (cutoff 04:00) dihitung
      // sekali oleh konsumen (riwayat/laporan) agar tidak bergeser dua hari.
      timestamp: start.millisecondsSinceEpoch,
      dateLabel: DateFormatters.formatRecordDateLabel(effective),
      shortDay: DateFormatters.shortWeekday(effective),
      bedtime: DateFormatters.formatHHMM(start),
      waketime: DateFormatters.formatHHMM(end),
      durationHours: double.parse((totalMins / 60.0).toStringAsFixed(4)),
      durationLabel: DateFormatters.formatMinsToHM(totalMins),
      cancelled: false,
    );
  }

  Future<void> _clearPendingSleepState() async {
    _pendingSleep = null;
    await _cache.savePendingSleep(null);
    await _deviceAdminService.clearPendingSleep();
  }

  void _resetWakeFlags() {
    _wakeSnoozeTimer?.cancel();
    _wakeSnoozeTimer = null;
    _isWakeAlarmOpen = false;
    _isWakeSummaryOpen = false;
    _wakeArrivalNotified = false;
    _wakeTimeHandled = false;
    _wakeAlarmStarted = false;
    _wakeAlarmDismissed = false;
    _activeWakeLimitMs = null;
  }

  /// Membersihkan seluruh state sesi tidur di memori (dan sisa sesi
  /// tersimpan) saat logout/ganti akun agar akun baru benar-benar bersih.
  Future<void> resetForAccount() async {
    _snooze60Timer?.cancel();
    _snooze60Timer = null;
    _snooze60ResumeAt = null;
    _resetWakeFlags();
    _activeSession = null;
    _pendingSleep = null;
    _isSleepLockOpen = false;
    _lastWakeRecord = null;
    _lastAutoTriggeredMinuteKey = null;
    try {
      await _cache.saveActiveSession(null);
      await _cache.savePendingSleep(null);
      await _deviceAdminService.clearPendingSleep();
    } catch (_) {
      // Abaikan kegagalan pembersihan native; state memori tetap bersih.
    }
    notifyListeners();
  }

  Future<void> _playWakeTone(
    AppSettings settings,
    SleepSchedule? activeSchedule,
    VoidCallback onAutoStoppedUnattended,
  ) async {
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
  }

  void startTicker({
    required SleepSchedule? Function() getActiveSchedule,
    required AppSettings Function() getSettings,
    required bool Function() isAuthenticated,
    required void Function() onAutoSleepTriggered,
    VoidCallback? onWakeTimeArrived,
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
      final now = DateTime.now();
      final currentHM = DateFormatters.formatHHMM(now);
      final minuteKey = '${now.year}-${now.month}-${now.day}-$currentHM';

      // Timer Flutter per detik: picu pelepasan Sleep Lock tepat saat jam
      // bangun tiba (pelengkap AlarmManager.setAlarmClock native).
      if ((_activeSession != null || _pendingSleep != null) &&
          !_wakeArrivalNotified &&
          onWakeTimeArrived != null) {
        final active =
            _activeSession ?? _cache.getActiveSession();
        DateTime? target;
        if (active != null && active.active) {
          target = _wakeTargetFor(active);
        } else {
          final pending = _pendingSleep ?? _cache.getPendingSleep();
          if (pending != null) {
            target = DateTime.fromMillisecondsSinceEpoch(pending.wakeTargetMs);
          }
        }
        if (target != null && !now.isBefore(target)) {
          _wakeArrivalNotified = true;
          onWakeTimeArrived();
        }
      }

      notifyListeners();

      if (_lastObservedMinuteKey == minuteKey) return;
      _lastObservedMinuteKey = minuteKey;

      if (!isAuthenticated() || _isSleepLockOpen || _isWakeAlarmOpen) return;
      if (_pendingSleep != null || _isWakeSummaryOpen) return;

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

  /// Masuk Sleep Lock untuk jadwal tidur aktif.
  ///
  /// [startAt] menimpa jam mulai sesi sebelumnya agar jam mulai tepat saat
  /// jadwal benar-benar dimulai (mis. 01:35, bukan sisa sesi 23:40).
  /// [recovering] hanya dipakai saat memulihkan sesi tidur yang memang masih
  /// berjalan setelah aplikasi dibuka ulang.
  Future<bool> enterSleepLock({
    required SleepSchedule? activeSchedule,
    required AppSettings settings,
    required Future<bool> Function() onRequestAdminPermission,
    DateTime? startAt,
    bool recovering = false,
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

    final savedSession = _cache.getActiveSession();
    final hadSavedSession = savedSession != null;
    final now = DateTime.now();
    final startDate = recovering && savedSession != null
        ? DateTime.fromMillisecondsSinceEpoch(savedSession.startTimeMs)
        : (startAt ?? now);
    final startMs = startDate.millisecondsSinceEpoch;
    final bedtime = activeSchedule?.bedtime ??
        (recovering && savedSession != null ? savedSession.bedtime : '22:30');
    final waketime = activeSchedule?.waketime ??
        (recovering && savedSession != null ? savedSession.waketime : '05:30');

    // Sesi baru selalu menimpa total sesi & pending lama (tidak menyisakan
    // session_start_time dari jadwal sebelumnya).
    await _cache.saveActiveSession(null);
    await _clearPendingSleepState();
    _pendingSleep = null;
    _resetWakeFlags();
    _lastWakeRecord = null;

    _activeSession = ActiveSleepSession(
      active: true,
      startTimeMs: startMs,
      bedtime: bedtime,
      waketime: waketime,
      scheduleId: activeSchedule?.id ??
          (recovering && savedSession != null ? savedSession.scheduleId : null),
    );
    await _cache.saveActiveSession(_activeSession);

    if (!recovering || !hadSavedSession) {
      await _notificationLogs.logSleepLockOn(
        startTime: DateTime.fromMillisecondsSinceEpoch(startMs),
      );
    }

    _isSleepLockOpen = true;
    notifyListeners();

    // Aktifkan penjaga layar kunci native. Jangan matikan/mengunci paksa
    // layar di sini: Sleep Lock menimpa layar aktif dengan SleepLockScreen.
    await _deviceAdminService.setSleepLockActive(true);
    // Kunci ketat (startLockTask) selama sesi tidur berlangsung.
    await _deviceAdminService.enableKioskLock();

    // Jadwalkan alarm bangun native (setAlarmClock) tepat detik ke-00.
    final wakeTarget = _wakeTargetFor(_activeSession!);
    if (wakeTarget != null) {
      final limitMs = _wakeLimitMsFor(wakeTarget, settings);
      _activeWakeLimitMs = limitMs;
      await _deviceAdminService.scheduleWakeAlarm(
        triggerAtMs: wakeTarget.millisecondsSinceEpoch,
        scheduleId: activeSchedule?.id ?? _activeSession!.scheduleId,
        scheduleTitle: activeSchedule?.label,
        startTimeMs: startMs,
        bedtime: bedtime,
        waketime: waketime,
        wakeLimitMs: limitMs ?? 0,
      );
    }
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
    await _deviceAdminService.disableKioskLock();
    await _deviceAdminService.cancelWakeAlarm();
    await _cache.saveActiveSession(null);
    await _clearPendingSleepState();
    _activeSession = null;
    _isSleepLockOpen = false;
    _resetWakeFlags();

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
    await _deviceAdminService.disableKioskLock();
    await _deviceAdminService.cancelWakeAlarm();
    await _cache.saveActiveSession(null);
    await _clearPendingSleepState();

    final now = DateTime.now();
    final startTime = _sessionStartTime(now);
    final totalMins = _actualMinutesBetween(startTime, now);
    final recordable = SleepValidators.isRecordableSleepSession(totalMins);

    SleepRecord? record;
    if (recordable) {
      final effective = SleepValidators.getEffectiveSleepDate(startTime);
      record = SleepRecord(
        id: 'hist-${now.millisecondsSinceEpoch}',
        timestamp: startTime.millisecondsSinceEpoch,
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
    _resetWakeFlags();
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
    await _deviceAdminService.disableKioskLock();
    await _deviceAdminService.cancelWakeAlarm();
    await _cache.saveActiveSession(null);
    await _clearPendingSleepState();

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
      timestamp: startTime.millisecondsSinceEpoch,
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
    _resetWakeFlags();
    notifyListeners();
    return record;
  }

  /// Dipanggil tepat saat jam bangun jadwal tiba (timer Flutter per detik
  /// maupun AlarmManager native).
  ///
  /// Urutan: lepas penguncian (Sleep Lock native, kiosk lock, alarm native),
  /// pindahkan sesi menjadi `pending_sleep_start_time` (BELUM dicatat selesai),
  /// lalu hanya bunyikan alarm bila masih dalam batas
  /// `wakeTime + repeatCount * snoozeInterval`. Bila batas sudah terlewat,
  /// sesi langsung ditutup dengan waktu sekarang dan tampil ringkasan tanpa
  /// alarm/layar alarm.
  Future<SleepRecord?> handleWakeTimeArrived({
    required AppSettings settings,
    required SleepSchedule? activeSchedule,
    required VoidCallback onAutoStoppedUnattended,
    String uid = 'local-user',
    HistoryProvider? historyProvider,
    ReportProvider? reportProvider,
    DateTime? reachedAt,
    Map<String, dynamic>? nativeInfo,
  }) async {
    final now = reachedAt ?? DateTime.now();
    await _deviceAdminService.setSleepLockActive(false);
    await _deviceAdminService.disableKioskLock();
    await _deviceAdminService.cancelWakeAlarm();
    _isSleepLockOpen = false;

    _pendingSleep ??= _cache.getPendingSleep();
    if (_pendingSleep == null && _activeSession == null) {
      final saved = _cache.getActiveSession();
      if (saved != null && saved.active) {
        _activeSession = saved;
      }
    }

    // Hindari pemrosesan ganda (mis. timer Flutter + alarm native).
    if (_wakeTimeHandled && _pendingSleep != null) {
      _activeSession = null;
      notifyListeners();
      return null;
    }

    if (_pendingSleep == null) {
      final active = _activeSession ?? _cache.getActiveSession();
      PendingSleepSession? pending;
      if (active != null && active.active) {
        final target = _wakeTargetFor(active);
        final targetMs =
            (nativeInfo?['wakeTargetMs'] as num?)?.toInt() ??
            target?.millisecondsSinceEpoch ??
            now.millisecondsSinceEpoch;
        pending = PendingSleepSession(
          startTimeMs: active.startTimeMs,
          bedtime: active.bedtime,
          waketime: active.waketime,
          wakeTargetMs: targetMs,
          wakeLimitMs: _wakeLimitMsFor(
            DateTime.fromMillisecondsSinceEpoch(targetMs),
            settings,
          ),
          scheduleId: active.scheduleId,
        );
      } else if (nativeInfo != null) {
        pending = _pendingFromNativeInfo(nativeInfo, fallbackNow: now);
      }
      if (pending != null) {
        _pendingSleep = pending;
        await _cache.savePendingSleep(pending);
        await _deviceAdminService.savePendingSleep(
          startTimeMs: pending.startTimeMs,
          bedtime: pending.bedtime,
          waketime: pending.waketime,
          wakeTargetMs: pending.wakeTargetMs,
          wakeLimitMs: pending.wakeLimitMs,
          scheduleId: pending.scheduleId,
        );
        await _cache.saveActiveSession(null);
        _setActiveWakeMeta(pending);
      }
    }

    _activeSession = null;
    _pendingSleep ??= _cache.getPendingSleep();
    final pending = _pendingSleep;
    _wakeArrivalNotified = true;
    _wakeTimeHandled = true;
    _activeWakeSnoozeMinutes = settings.snoozeMinutes;
    if (pending != null) {
      // Pastikan penyimpanan native juga memuat pending, termasuk saat
      // timer Flutter (bukan AlarmManager) yang memicu jam bangun.
      await _cache.savePendingSleep(pending);
      await _deviceAdminService.savePendingSleep(
        startTimeMs: pending.startTimeMs,
        bedtime: pending.bedtime,
        waketime: pending.waketime,
        wakeTargetMs: pending.wakeTargetMs,
        wakeLimitMs: pending.wakeLimitMs,
        scheduleId: pending.scheduleId,
      );
    }
    if (pending == null) {
      notifyListeners();
      return null;
    }
    _setActiveWakeMeta(pending);

    if (!pending.isWithinWakeWindow(now)) {
      // Batas repeat/snooze terlambat: jangan bunyikan alarm, jangan tampilkan
      // layar alarm lagi. Catat tidur saat ini dan tampilkan ringkasan.
      return finalizePendingSleepOnUserPresent(
        settings: settings,
        activeSchedule: activeSchedule,
        onAutoStoppedUnattended: onAutoStoppedUnattended,
        uid: uid,
        historyProvider: historyProvider,
        reportProvider: reportProvider,
        presentAt: now,
        forceNoAlarm: true,
      );
    }

    // Hentikan musik tidur sebelum alarm bangun berbunyi.
    await _audioService.stopAll();
    if (settings.wakeAlarmEnabled && !_wakeAlarmDismissed) {
      _isWakeAlarmOpen = true;
      _isWakeSummaryOpen = false;
      _wakeAlarmStarted = true;
      notifyListeners();
      await _playWakeTone(
        settings,
        activeSchedule,
        onAutoStoppedUnattended,
      );
    } else {
      _isWakeAlarmOpen = false;
      notifyListeners();
    }
    return null;
  }

  /// Kompatibilitas lama: memanggil pelepasan Sleep Lock saat jam bangun.
  Future<SleepRecord?> triggerWakeAlarm({
    required AppSettings settings,
    required SleepSchedule? activeSchedule,
    required VoidCallback onAutoStoppedUnattended,
    String uid = 'local-user',
    HistoryProvider? historyProvider,
    ReportProvider? reportProvider,
  }) {
    return handleWakeTimeArrived(
      settings: settings,
      activeSchedule: activeSchedule,
      onAutoStoppedUnattended: onAutoStoppedUnattended,
      uid: uid,
      historyProvider: historyProvider,
      reportProvider: reportProvider,
    );
  }

  /// Dipanggil saat pengguna benar-benar membuka HP (ACTION_USER_PRESENT)
  /// atau membuka kembali aplikasi setelah waktu bangun. Menutup sesi tidur
  /// dengan waktu selesai [presentAt], lalu menampilkan ringkasan di Dashboard.
  Future<SleepRecord?> finalizePendingSleepOnUserPresent({
    required AppSettings settings,
    required SleepSchedule? activeSchedule,
    required VoidCallback onAutoStoppedUnattended,
    String uid = 'local-user',
    HistoryProvider? historyProvider,
    ReportProvider? reportProvider,
    DateTime? presentAt,
    Map<String, dynamic>? nativeInfo,
    bool forceNoAlarm = false,
  }) async {
    final end = presentAt ?? DateTime.now();
    var pending = _pendingSleep ?? _cache.getPendingSleep();
    if (pending == null && nativeInfo != null) {
      pending = _pendingFromNativeInfo(nativeInfo, fallbackNow: end);
    }
    if (pending == null) {
      final active = _activeSession ?? _cache.getActiveSession();
      if (active != null && active.active) {
        final target = _wakeTargetFor(active);
        if (target != null && !end.isBefore(target)) {
          pending = PendingSleepSession(
            startTimeMs: active.startTimeMs,
            bedtime: active.bedtime,
            waketime: active.waketime,
            wakeTargetMs: target.millisecondsSinceEpoch,
            wakeLimitMs: _wakeLimitMsFor(target, settings),
            scheduleId: active.scheduleId,
          );
        }
      }
    }

    // Sudah pernah dicatat: jangan catat ganda.
    if (pending == null) {
      final existing = _lastWakeRecord;
      if (existing != null) {
        _activeSession = null;
        _isSleepLockOpen = false;
        final limit = _activeWakeLimitMs;
        final withinWindow = limit == null ||
            limit <= 0 ||
            end.millisecondsSinceEpoch <= limit;
        if (forceNoAlarm || !withinWindow || _wakeAlarmDismissed) {
          _wakeSnoozeTimer?.cancel();
          _wakeSnoozeTimer = null;
          await _audioService.stopAll();
          _isWakeAlarmOpen = false;
          _isWakeSummaryOpen = true;
        } else if (_isWakeAlarmOpen) {
          _isWakeSummaryOpen = false;
        }
        notifyListeners();
      }
      return existing;
    }

    _setActiveWakeMeta(pending);
    _pendingSleep = pending;

    final start = DateTime.fromMillisecondsSinceEpoch(pending.startTimeMs);
    final totalMins = _actualMinutesBetween(start, end);
    final record = _buildRecord(start, end, totalMins);

    _lastWakeRecord = record;
    _activeSession = null;
    _pendingSleep = null;
    _isSleepLockOpen = false;
    _wakeArrivalNotified = true;
    _wakeTimeHandled = true;

    await _cache.saveActiveSession(null);
    await _cache.savePendingSleep(null);
    await _deviceAdminService.clearPendingSleep();

    if (historyProvider != null) {
      await historyProvider.addRecord(uid, record);
    }
    reportProvider?.addLocalRecord(record);
    await _notificationLogs.logSleepLockCompleted(
      durationMinutes: totalMins,
      finishedAt: end,
    );

    final withinWindow = !forceNoAlarm && pending.isWithinWakeWindow(end);
    final alarmActive =
        withinWindow &&
        settings.wakeAlarmEnabled &&
        !_wakeAlarmDismissed &&
        (!_wakeAlarmStarted || _isWakeAlarmOpen);

    if (alarmActive) {
      _isWakeAlarmOpen = true;
      _isWakeSummaryOpen = false;
      if (!_wakeAlarmStarted) {
        _wakeAlarmStarted = true;
        notifyListeners();
        await _playWakeTone(settings, activeSchedule, onAutoStoppedUnattended);
      }
    } else {
      if (!withinWindow ||
          forceNoAlarm ||
          !settings.wakeAlarmEnabled ||
          _wakeAlarmDismissed) {
        _wakeSnoozeTimer?.cancel();
        _wakeSnoozeTimer = null;
        await _audioService.stopAll();
      }
      _isWakeAlarmOpen = false;
      _isWakeSummaryOpen = true;
    }
    notifyListeners();
    return record;
  }

  void adjustActiveWakeSnooze(int delta) {
    _activeWakeSnoozeMinutes = (_activeWakeSnoozeMinutes + delta).clamp(1, 60);
    notifyListeners();
  }

  Future<void> snoozeWakeAlarm({required VoidCallback onSnoozeExpired}) async {
    await _audioService.stopAll();
    _isWakeAlarmOpen = false;
    _wakeAlarmDismissed = false;
    _wakeSnoozeTimer?.cancel();
    await _notificationService.scheduleSnoozeAlarm(_activeWakeSnoozeMinutes);
    _wakeSnoozeTimer = Timer(
      Duration(minutes: _activeWakeSnoozeMinutes),
      () {
        _wakeSnoozeTimer = null;
        onSnoozeExpired();
      },
    );
    notifyListeners();
  }

  /// Memutar ulang nada alarm setelah masa tunda, tetap dibatasi
  /// `wakeTime + repeatCount * snoozeInterval`.
  Future<void> triggerSnoozedWakeAlarm({
    required AppSettings settings,
    required SleepSchedule? activeSchedule,
    required VoidCallback onAutoStoppedUnattended,
  }) async {
    if (_wakeAlarmDismissed) return;
    final now = DateTime.now();
    final limit = _activeWakeLimitMs;
    if (limit != null && limit > 0 && now.millisecondsSinceEpoch > limit) {
      await _audioService.stopAll();
      _isWakeAlarmOpen = false;
      notifyListeners();
      return;
    }
    if (!settings.wakeAlarmEnabled) {
      await _audioService.stopAll();
      _isWakeAlarmOpen = false;
      notifyListeners();
      return;
    }
    if (_pendingSleep == null && _lastWakeRecord == null) return;
    _activeWakeSnoozeMinutes = settings.snoozeMinutes;
    await _audioService.stopAll();
    _isWakeAlarmOpen = true;
    _isWakeSummaryOpen = false;
    _wakeAlarmStarted = true;
    notifyListeners();
    await _playWakeTone(settings, activeSchedule, onAutoStoppedUnattended);
  }

  /// Mematikan nada alarm bangun tanpa mencatat ulang sesi tidur.
  Future<void> dismissWakeAlarm() async {
    _wakeSnoozeTimer?.cancel();
    _wakeSnoozeTimer = null;
    await _audioService.stopAll();
    _isWakeAlarmOpen = false;
    _wakeAlarmDismissed = true;
    notifyListeners();
  }

  /// Menutup banner ringkasan "Selamat Pagi!" di Dashboard.
  void dismissWakeSummary() {
    _isWakeSummaryOpen = false;
    notifyListeners();
  }

  Future<SleepRecord> dismissWakeAlarmAndSave({
    required String uid,
    required HistoryProvider historyProvider,
    required ReportProvider reportProvider,
    SleepSchedule? activeSchedule,
  }) async {
    _wakeSnoozeTimer?.cancel();
    _wakeSnoozeTimer = null;
    await _audioService.stopAll();
    await _deviceAdminService.setSleepLockActive(false);
    await _deviceAdminService.disableKioskLock();
    await _deviceAdminService.cancelWakeAlarm();

    final existing = _lastWakeRecord;
    if (existing != null && _pendingSleep == null) {
      _isWakeAlarmOpen = false;
      _wakeAlarmDismissed = true;
      notifyListeners();
      return existing;
    }

    final now = DateTime.now();
    final pending = _pendingSleep ?? _cache.getPendingSleep();
    final active = _activeSession ?? _cache.getActiveSession();
    final startMs = pending?.startTimeMs ??
        active?.startTimeMs ??
        now.millisecondsSinceEpoch;
    final start = DateTime.fromMillisecondsSinceEpoch(startMs);
    final totalMins = _actualMinutesBetween(start, now);
    final record = _buildRecord(start, now, totalMins);

    _lastWakeRecord = record;
    _pendingSleep = null;
    _activeSession = null;
    _isSleepLockOpen = false;
    await _cache.saveActiveSession(null);
    await _cache.savePendingSleep(null);
    await _deviceAdminService.clearPendingSleep();

    await historyProvider.addRecord(uid, record);
    reportProvider.addLocalRecord(record);
    await _notificationLogs.logSleepLockCompleted(
      durationMinutes: totalMins,
      finishedAt: now,
    );

    _isWakeAlarmOpen = false;
    _isWakeSummaryOpen = false;
    _wakeAlarmDismissed = true;
    _wakeArrivalNotified = true;
    _wakeTimeHandled = true;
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
