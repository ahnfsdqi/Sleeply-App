import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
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

class _SleeplyAppState extends State<SleeplyApp> {
  _RootView _currentView = _RootView.splash;
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  bool _pendingNativeSleepLock = false;
  late final DeviceAdminService _deviceAdminService;

  @override
  void initState() {
    super.initState();
    // AlarmManager native dapat memicu Sleep Lock saat aplikasi masih
    // berjalan di latar belakang atau berada di layar lain.
    _deviceAdminService = context.read<DeviceAdminService>();
    _deviceAdminService.setSleepLockTriggerHandler(
      _handleNativeSleepLockTrigger,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SleepSessionProvider>().startTicker(
        getActiveSchedule: () =>
            context.read<ScheduleProvider>().activeSchedule,
        getSettings: () => context.read<SettingsProvider>().settings,
        isAuthenticated: () => context.read<AuthProvider>().isAuthenticated,
        onAutoSleepTriggered: () => _openSleepLock(isAuto: true),
      );
    });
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
    if (_currentView != _RootView.main && _currentView != _RootView.wakeAlarm) {
      _pendingNativeSleepLock = true;
      await deviceAdmin.clearPendingSleepLockTrigger();
      return;
    }

    await deviceAdmin.clearPendingSleepLockTrigger();
    if (!mounted) return;
    await _openSleepLock(isAuto: true);
  }

  Future<void> _openSleepLock({bool isAuto = false}) async {
    final schedProv = context.read<ScheduleProvider>();
    final settingsProv = context.read<SettingsProvider>();
    final sessionProv = context.read<SleepSessionProvider>();

    final entered = await sessionProv.enterSleepLock(
      activeSchedule: schedProv.activeSchedule,
      settings: settingsProv.settings,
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

  /// Keluar dari Sleep Lock dengan aman: hentikan audio/musik tidur, matikan
  /// penjaga native (termasuk stopLockTask), lalu kembali ke halaman utama.
  void _exitSleepLockSafely() {
    _performSleepLockExit();
  }

  Future<void> _performSleepLockExit() async {
    try {
      await context.read<SleepAudioService>().stopAll();
    } catch (_) {
      // Abaikan bila audio sudah berhenti.
    }
    try {
      await context.read<DeviceAdminService>().setSleepLockActive(false);
    } catch (_) {
      // Abaikan bila native tidak tersedia (non-Android).
    }
    if (!mounted) return;
    setState(() => _currentView = _RootView.main);
  }

  Future<void> _triggerWakeAlarm() async {
    final schedProv = context.read<ScheduleProvider>();
    final settingsProv = context.read<SettingsProvider>();
    final sessionProv = context.read<SleepSessionProvider>();

    setState(() => _currentView = _RootView.wakeAlarm);
    await sessionProv.triggerWakeAlarm(
      settings: settingsProv.settings,
      activeSchedule: schedProv.activeSchedule,
      onAutoStoppedUnattended: () {
        if (mounted) setState(() => _currentView = _RootView.main);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<SettingsProvider>().isDark;

    return MaterialApp(
      navigatorKey: _navKey,
      title: 'Sleeply',
      debugShowCheckedModeBanner: false,
      theme: SleeplyTheme.light(),
      darkTheme: SleeplyTheme.dark(),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      home: _buildCurrentScreen(),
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
          onRecoverSleepLock: (nativeTriggered) async {
            _pendingNativeSleepLock = false;
            final saved = context
                .read<SleepSessionProvider>()
                .getSavedSessionForRecovery();
            if (saved != null || nativeTriggered) {
              await context.read<SleepSessionProvider>().enterSleepLock(
                activeSchedule: context.read<ScheduleProvider>().activeSchedule,
                settings: context.read<SettingsProvider>().settings,
                onRequestAdminPermission: () async => true,
                recoveredStartTime: saved != null
                    ? DateTime.fromMillisecondsSinceEpoch(saved.startTimeMs)
                    : null,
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
        return MainShellScreen(
          onReplayOnboarding: () =>
              setState(() => _currentView = _RootView.onboarding),
          onLoggedOut: () => setState(() => _currentView = _RootView.auth),
        );
      case _RootView.sleepLock:
        return SleepLockScreen(
          onWakeTimeArrived: _triggerWakeAlarm,
          onExitToDashboard: () => _exitSleepLockSafely(),
          onResumeAfterSnooze: () => _openSleepLock(isAuto: true),
        );
      case _RootView.wakeAlarm:
        return WakeAlarmScreen(
          onDismissed: () => setState(() => _currentView = _RootView.main),
          onSnoozed: () => setState(() => _currentView = _RootView.main),
        );
    }
  }

  @override
  void dispose() {
    _deviceAdminService.setSleepLockTriggerHandler(null);
    super.dispose();
  }
}
