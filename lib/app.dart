import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/history_provider.dart';
import 'providers/notification_log_provider.dart';
import 'providers/report_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/sleep_session_provider.dart';
import 'services/audio_service.dart';
import 'services/device_admin_service.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/sleep_lock_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/wake_alarm_screen.dart';
import 'theme/sleeply_theme.dart';
import 'widgets/modals/device_admin_modal.dart';
import 'widgets/sleeply_toast.dart';

enum _RootView { splash, onboarding, auth, main, sleepLock, wakeAlarm }

class SleeplyApp extends StatefulWidget {
  const SleeplyApp({super.key});

  @override
  State<SleeplyApp> createState() => _SleeplyAppState();
}

class _SleeplyAppState extends State<SleeplyApp>
    with WidgetsBindingObserver {
  _RootView _currentView = _RootView.splash;
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  bool _pendingNativeSleepLock = false;
  late final DeviceAdminService _deviceAdminService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // AlarmManager native dapat memicu Sleep Lock maupun alarm bangun saat
    // aplikasi masih berjalan di latar belakang atau berada di layar lain.
    _deviceAdminService = context.read<DeviceAdminService>();
    _deviceAdminService.setSleepLockTriggerHandler(
      _handleNativeSleepLockTrigger,
    );
    _deviceAdminService.setWakeAlarmTriggerHandler(
      _handleNativeWakeAlarmTrigger,
    );
    _deviceAdminService.setWakeSummaryTriggerHandler(
      _handleNativeWakeSummaryTrigger,
    );
    final notificationLogs = context.read<NotificationLogProvider>();
    _deviceAdminService.setBedtimeReminderLogHandler((data) async {
      final timestampMs = (data['timestampMs'] as num?)?.toInt() ?? 0;
      await notificationLogs.logBedtimeReminder(
        reminderMinutes: (data['reminderMinutes'] as num?)?.toInt(),
        bedtime: data['bedtime'] as String?,
        message: data['message'] as String?,
        at: timestampMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(timestampMs)
            : null,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SleepSessionProvider>().startTicker(
        getActiveSchedule: () =>
            context.read<ScheduleProvider>().activeSchedule,
        getSettings: () => context.read<SettingsProvider>().settings,
        isAuthenticated: () => context.read<AuthProvider>().isAuthenticated,
        onAutoSleepTriggered: () => _openSleepLock(isAuto: true),
        onWakeTimeArrived: () => _triggerWakeAlarm(),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _handleAppResumed();
    }
  }

  /// Saat aplikasi kembali ke depan setelah jam bangun: bila HP sudah tidak
  /// terkunci, tutup sesi pending dengan waktu sekarang. Bila layar masih
  /// terkunci, tunggu ACTION_USER_PRESENT.
  Future<void> _handleAppResumed() async {
    if (!mounted) return;
    if (_currentView == _RootView.wakeAlarm) {
      // WakeAlarmScreen wajib tetap tampil dan alarm terus berbunyi sampai
      // pengguna menyelesaikan geseran "Slide to Unlock".
      await context.read<SleepSessionProvider>().ensureWakeAlarmRinging(
        settings: context.read<SettingsProvider>().settings,
        activeSchedule: context.read<ScheduleProvider>().activeSchedule,
      );
      return;
    }
    if (_currentView != _RootView.main) {
      return;
    }
    final session = context.read<SleepSessionProvider>();
    // Beri kesempatan trigger native (alarm bangun/user present) diproses
    // lebih dulu agar tidak terjadi pencatatan ganda.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    if (_currentView != _RootView.main) {
      return;
    }

    final pendingSummary =
        await _deviceAdminService.consumeWakeSummaryTrigger() ??
        await _deviceAdminService.takeStashedWakeSummaryTrigger();
    if (pendingSummary != null) {
      await _deviceAdminService.clearPendingWakeSummaryTrigger();
      if (mounted) {
        await _finalizePendingSleepOnUserPresent(nativeInfo: pendingSummary);
      }
      return;
    }

    final snapshot = await _deviceAdminService.getPendingSleepSnapshot();
    final snapshotPending =
        snapshot != null &&
        snapshot['active'] != true &&
        ((snapshot['startTimeMs'] as num?)?.toInt() ?? 0) > 0;
    if (!session.hasPendingSleep && !snapshotPending) return;

    // Jangan finalisasi selama layar HP masih terkunci.
    if (await _deviceAdminService.isDeviceLocked()) return;
    if (!mounted) return;
    if (_currentView != _RootView.main) {
      return;
    }

    final targetMs =
        session.pendingSleep?.wakeTargetMs ??
        (snapshot?['wakeTargetMs'] as num?)?.toInt() ??
        0;
    if (targetMs <= 0 ||
        DateTime.now().millisecondsSinceEpoch < targetMs) {
      return;
    }

    await _finalizePendingSleepOnUserPresent(nativeInfo: snapshot);
  }

  DateTime? _triggeredAtFrom(Map<String, dynamic> data) {
    final ms = (data['triggeredAtMs'] as num?)?.toInt();
    if (ms == null || ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> _handleNativeSleepLockTrigger(Map<String, dynamic> data) async {
    if (!mounted) return;

    if (_currentView == _RootView.splash) {
      // SplashScreen akan membaca dan merutekan trigger setelah data siap.
      _pendingNativeSleepLock = true;
      return;
    }

    final deviceAdmin = _deviceAdminService;
    if (_currentView == _RootView.sleepLock ||
        context.read<SleepSessionProvider>().isSleepLockOpen) {
      await deviceAdmin.clearPendingSleepLockTrigger();
      return;
    }
    if (_currentView != _RootView.main) {
      _pendingNativeSleepLock = true;
      await deviceAdmin.clearPendingSleepLockTrigger();
      return;
    }

    await deviceAdmin.clearPendingSleepLockTrigger();
    if (!mounted) return;
    await _openSleepLock(
      isAuto: true,
      startAt: _triggeredAtFrom(data),
    );
  }

  Future<void> _handleNativeWakeAlarmTrigger(
    Map<String, dynamic> data,
  ) async {
    if (!mounted) return;

    if (_currentView == _RootView.splash) {
      // SplashScreen membaca trigger alarm bangun native saat bootstrap.
      return;
    }

    await _deviceAdminService.clearPendingWakeAlarmTrigger();
    if (!mounted) return;
    await _handleWakeTimeArrived(nativeInfo: data);
  }

  Future<void> _handleNativeWakeSummaryTrigger(
    Map<String, dynamic> data,
  ) async {
    if (!mounted) return;

    if (_currentView == _RootView.splash) {
      // SplashScreen membaca trigger HP dibuka saat bootstrap.
      return;
    }

    await _deviceAdminService.clearPendingWakeSummaryTrigger();
    if (!mounted) return;
    await _finalizePendingSleepOnUserPresent(nativeInfo: data);
  }

  Future<void> _openSleepLock({
    bool isAuto = false,
    DateTime? startAt,
  }) async {
    final schedProv = context.read<ScheduleProvider>();
    final settingsProv = context.read<SettingsProvider>();
    final sessionProv = context.read<SleepSessionProvider>();

    final entered = await sessionProv.enterSleepLock(
      activeSchedule: schedProv.activeSchedule,
      settings: settingsProv.settings,
      startAt: startAt,
      onRequestAdminPermission: () async {
        final ctx = _navKey.currentContext;
        if (ctx == null) return false;
        final approved = await showDeviceAdminPermissionDialog(ctx);
        if (!approved) return false;
        return settingsProv.enableDeviceAdmin();
      },
    );

    if (!entered || !mounted) return;
    setState(() => _currentView = _RootView.sleepLock);

    if (isAuto) {
      final ctx = _navKey.currentContext;
      if (ctx != null && ctx.mounted) {
        showSleeplyToast(
          ctx,
          'Waktu tidur tiba! Layar terkunci otomatis & musik diputar.',
        );
      }
    }
  }

  /// Keluar dari Sleep Lock dengan aman: hentikan musik tidur, matikan
  /// penjaga native + kiosk lock + alarm bangun native, lalu kembali ke
  /// Dashboard (MainShellScreen).
  Future<void> _exitSleepLockSafely() async {
    final audio = context.read<SleepAudioService>();
    final deviceAdmin = context.read<DeviceAdminService>();
    try {
      await audio.stopAll();
    } catch (_) {
      // Abaikan bila audio sudah berhenti.
    }
    try {
      await deviceAdmin.setSleepLockActive(false);
      await deviceAdmin.disableKioskLock();
      await deviceAdmin.cancelWakeAlarm();
    } catch (_) {
      // Abaikan bila native tidak tersedia (non-Android).
    }
    if (!mounted) return;
    setState(() => _currentView = _RootView.main);
  }

  /// Jam bangun jadwal tiba (timer Flutter per detik atau AlarmManager
  /// native): lepas Sleep Lock/kiosk, simpan sesi sebagai pending, dan jangan
  /// tutup catatan tidur sampai pengguna benar-benar membuka HP.
  Future<void> _handleWakeTimeArrived({
    Map<String, dynamic>? nativeInfo,
  }) async {
    if (!mounted) return;
    final schedProv = context.read<ScheduleProvider>();
    final settingsProv = context.read<SettingsProvider>();
    final sessionProv = context.read<SleepSessionProvider>();
    final authProv = context.read<AuthProvider>();
    final historyProv = context.read<HistoryProvider>();
    final reportProv = context.read<ReportProvider>();

    // Langsung tampilkan WakeAlarmScreen penuh tanpa sempat menampilkan
    // Dashboard, sekaligus keluar dari SleepLockScreen.
    setState(() => _currentView = _RootView.wakeAlarm);
    await sessionProv.handleWakeTimeArrived(
      settings: settingsProv.settings,
      activeSchedule: schedProv.activeSchedule,
      uid: authProv.user?.uid ?? 'local-user',
      historyProvider: historyProv,
      reportProvider: reportProv,
      nativeInfo: nativeInfo,
    );
    if (!mounted) return;
    // Alarm basi tanpa sesi aktif/pending: jangan biarkan layar alarm kosong.
    if (_currentView == _RootView.wakeAlarm &&
        !sessionProv.isWakeAlarmOpen) {
      setState(() => _currentView = _RootView.main);
    }
  }

  Future<void> _triggerWakeAlarm() => _handleWakeTimeArrived();

  /// Pengguna membuka HP (ACTION_USER_PRESENT) atau membuka aplikasi lagi:
  /// catat waktu selesai tidur tepat saat itu.
  Future<void> _finalizePendingSleepOnUserPresent({
    Map<String, dynamic>? nativeInfo,
  }) async {
    if (!mounted) return;
    final schedProv = context.read<ScheduleProvider>();
    final settingsProv = context.read<SettingsProvider>();
    final sessionProv = context.read<SleepSessionProvider>();
    final authProv = context.read<AuthProvider>();
    final historyProv = context.read<HistoryProvider>();
    final reportProv = context.read<ReportProvider>();

    final presentMs =
        (nativeInfo?['userPresentAtMs'] as num?)?.toInt() ??
        (nativeInfo?['triggeredAtMs'] as num?)?.toInt();
    final presentAt = presentMs != null && presentMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(presentMs)
        : DateTime.now();

    await sessionProv.finalizePendingSleepOnUserPresent(
      settings: settingsProv.settings,
      activeSchedule: schedProv.activeSchedule,
      uid: authProv.user?.uid ?? 'local-user',
      historyProvider: historyProv,
      reportProvider: reportProv,
      presentAt: presentAt,
      nativeInfo: nativeInfo,
    );
    if (!mounted) return;
    // Jangan lewati WakeAlarmScreen: bila alarm belum dimatikan, tetap
    // arahkan ke layar alarm penuh.
    setState(() {
      _currentView = sessionProv.isWakeAlarmOpen
          ? _RootView.wakeAlarm
          : _RootView.main;
    });
  }

  void _handleWakeAlarmDismissed() {
    if (!mounted) return;
    setState(() => _currentView = _RootView.main);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navKey,
      title: 'Sleeply',
      debugShowCheckedModeBanner: false,
      // Sleeply selalu memakai tema terang utama tanpa opsi tema gelap.
      theme: SleeplyTheme.light(),
      themeMode: ThemeMode.light,
      home: _buildCurrentScreen(),
    );
  }

  Widget _buildMainOrWakeAlarm() {
    return Consumer<SleepSessionProvider>(
      builder: (context, session, _) {
        if (session.isWakeAlarmOpen) {
          return WakeAlarmScreen(onDismissed: _handleWakeAlarmDismissed);
        }
        return MainShellScreen(
          onReplayOnboarding: () =>
              setState(() => _currentView = _RootView.onboarding),
          onLoggedOut: () => setState(() => _currentView = _RootView.auth),
        );
      },
    );
  }

  Widget _buildCurrentScreen() {
    switch (_currentView) {
      case _RootView.splash:
        return SplashScreen(
          onAuthenticated: () => setState(() => _currentView = _RootView.main),
          onUnauthenticated: () =>
              setState(() => _currentView = _RootView.auth),
          hasPendingNativeSleepLock: () => _pendingNativeSleepLock,
          onRecoverWakeAlarm: (trigger) async {
            await _deviceAdminService.clearPendingWakeAlarmTrigger();
            if (!mounted) return;
            await _handleWakeTimeArrived(nativeInfo: trigger);
          },
          onRecoverWakeSummary: (trigger) async {
            await _deviceAdminService.clearPendingWakeSummaryTrigger();
            if (!mounted) return;
            await _finalizePendingSleepOnUserPresent(nativeInfo: trigger);
          },
          onRecoverSleepLock: (nativeTriggered, triggeredAt) async {
            _pendingNativeSleepLock = false;
            final sessionProv = context.read<SleepSessionProvider>();
            final saved = sessionProv.getSavedSessionForRecovery();
            if (nativeTriggered) {
              // Jadwal tidur baru dimulai: timpa total sesi lama (termasuk
              // sisa session_start_time dari jadwal sebelumnya).
              await sessionProv.enterSleepLock(
                activeSchedule: context.read<ScheduleProvider>().activeSchedule,
                settings: context.read<SettingsProvider>().settings,
                onRequestAdminPermission: () async => true,
                startAt: triggeredAt ?? DateTime.now(),
              );
              if (mounted) setState(() => _currentView = _RootView.sleepLock);
            } else if (saved != null) {
              await sessionProv.enterSleepLock(
                activeSchedule: context.read<ScheduleProvider>().activeSchedule,
                settings: context.read<SettingsProvider>().settings,
                onRequestAdminPermission: () async => true,
                recovering: true,
              );
              if (mounted) setState(() => _currentView = _RootView.sleepLock);
            } else if (triggeredAt != null) {
              await sessionProv.enterSleepLock(
                activeSchedule: context.read<ScheduleProvider>().activeSchedule,
                settings: context.read<SettingsProvider>().settings,
                onRequestAdminPermission: () async => true,
                startAt: triggeredAt,
              );
              if (mounted) setState(() => _currentView = _RootView.sleepLock);
            } else {
              setState(() => _currentView = _RootView.main);
            }
          },
        );
      case _RootView.onboarding:
        return OnboardingScreen(
          onFinished: () {
            final isAuth = context.read<AuthProvider>().isAuthenticated;
            setState(
              () => _currentView = isAuth ? _RootView.main : _RootView.auth,
            );
          },
        );
      case _RootView.auth:
        return AuthScreen(
          onAuthSuccess: () =>
              setState(() => _currentView = _RootView.onboarding),
        );
      case _RootView.main:
        return _buildMainOrWakeAlarm();
      case _RootView.sleepLock:
        return SleepLockScreen(
          onWakeTimeArrived: _triggerWakeAlarm,
          onExitToDashboard: () => _exitSleepLockSafely(),
          onResumeAfterSnooze: () => _openSleepLock(isAuto: true),
        );
      case _RootView.wakeAlarm:
        return WakeAlarmScreen(onDismissed: _handleWakeAlarmDismissed);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deviceAdminService.setSleepLockTriggerHandler(null);
    _deviceAdminService.setWakeAlarmTriggerHandler(null);
    _deviceAdminService.setWakeSummaryTriggerHandler(null);
    _deviceAdminService.setBedtimeReminderLogHandler(null);
    super.dispose();
  }
}
