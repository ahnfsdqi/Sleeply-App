import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/notification_log_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../services/device_admin_service.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onAuthenticated,
    required this.onUnauthenticated,
    required this.onRecoverSleepLock,
    required this.onRecoverWakeAlarm,
    required this.onRecoverWakeSummary,
    this.hasPendingNativeSleepLock,
  });

  final VoidCallback onAuthenticated;
  final VoidCallback onUnauthenticated;
  final void Function(bool nativeTriggered, DateTime? triggeredAt)
      onRecoverSleepLock;
  final void Function(Map<String, dynamic> trigger) onRecoverWakeAlarm;
  final void Function(Map<String, dynamic> trigger) onRecoverWakeSummary;
  final bool Function()? hasPendingNativeSleepLock;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String _statusText = 'Memeriksa status sesi login & jadwal tidur...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runStartupCheck());
  }

  Future<void> _runStartupCheck() async {
    final auth = context.read<AuthProvider>();
    final settings = context.read<SettingsProvider>();
    final schedules = context.read<ScheduleProvider>();
    final history = context.read<HistoryProvider>();
    final report = context.read<ReportProvider>();
    final session = context.read<SleepSessionProvider>();

    await auth.restoreSession();
    await settings.syncSystemAdminStatus();

    if (!mounted) return;
    final hasSession = auth.isAuthenticated;

    setState(() {
      _statusText = hasSession
          ? 'Sesi akun aktif! Membuka Dashboard Sleeply...'
          : 'Belum ada sesi akun. Membuka halaman Login/Register...';
    });

    if (hasSession && auth.user != null) {
      final uid = auth.user!.uid;
      final notificationLogs = context.read<NotificationLogProvider>();
      final deviceAdmin = context.read<DeviceAdminService>();
      // Setiap akun hanya membaca data dengan UID-nya sendiri.
      notificationLogs.loadForUser(uid);
      final pendingReminderLogs =
          await deviceAdmin.consumePendingBedtimeReminderLogs();
      for (final item in pendingReminderLogs) {
        final ts = (item['timestampMs'] as num?)?.toInt() ?? 0;
        await notificationLogs.logBedtimeReminder(
          reminderMinutes: (item['reminderMinutes'] as num?)?.toInt(),
          bedtime: item['bedtime'] as String?,
          message: item['message'] as String?,
          at: ts > 0 ? DateTime.fromMillisecondsSinceEpoch(ts) : null,
        );
      }
      await Future.wait([
        schedules.loadSchedules(uid, settings.settings),
        history.loadInitial(uid),
        report.loadReportData(uid),
      ]);
    }

    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    if (!hasSession) {
      widget.onUnauthenticated();
      return;
    }

    // BB-07: Pemulihan sesi Sleep Lock aktif dari penyimpanan lokal atau
    // trigger alarm tidur native Android (aplikasi dibuka dari keadaan mati).
    final savedSession = session.getSavedSessionForRecovery();
    final deviceAdmin = context.read<DeviceAdminService>();

    // 1) HP baru dibuka (ACTION_USER_PRESENT): tutup sesi pending dengan
    //    waktu unlock.
    final wakeSummaryTrigger =
        await deviceAdmin.consumeWakeSummaryTrigger() ??
        await deviceAdmin.takeStashedWakeSummaryTrigger();
    if (wakeSummaryTrigger != null) {
      await deviceAdmin.takeStashedWakeSummaryTrigger();
      widget.onRecoverWakeSummary(wakeSummaryTrigger);
      return;
    }

    // 2) Alarm bangun native tiba lebih dulu: lepas Sleep Lock dan buka
    //    layar alarm penuh WakeAlarmScreen.
    final wakeTrigger =
        await deviceAdmin.consumeWakeAlarmTrigger() ??
        await deviceAdmin.takeStashedWakeAlarmTrigger();
    if (wakeTrigger != null) {
      // Buang salinan tersisa agar tidak memicu alarm bangun dua kali.
      await deviceAdmin.takeStashedWakeAlarmTrigger();
      widget.onRecoverWakeAlarm(wakeTrigger);
      return;
    }

    // 3) Snapshot native: bila jam bangun sudah lewat tetapi aplikasi mati,
    //    jangan kembalikan Sleep Lock. Catat sesi saat aplikasi dibuka.
    final snapshot = await deviceAdmin.getPendingSleepSnapshot();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var snapshotActive = false;
    DateTime? snapshotStart;
    if (snapshot != null) {
      final isActive = snapshot['active'] == true;
      final startMs = (snapshot['startTimeMs'] as num?)?.toInt() ?? 0;
      final targetMs = (snapshot['wakeTargetMs'] as num?)?.toInt() ?? 0;
      if (startMs > 0 && !isActive && (targetMs <= 0 || nowMs >= targetMs)) {
        final presentMs =
            (snapshot['userPresentAtMs'] as num?)?.toInt() ?? nowMs;
        widget.onRecoverWakeSummary({
          ...snapshot,
          'source': 'pending_sleep_snapshot',
          'route': 'wake_summary',
          'triggeredAtMs': nowMs,
          'userPresentAtMs': presentMs,
        });
        return;
      }
      if (startMs > 0 && isActive) {
        snapshotActive = true;
        snapshotStart = DateTime.fromMillisecondsSinceEpoch(startMs);
      }
    }

    final consumedTrigger = await deviceAdmin.consumeSleepLockTrigger();
    final stashedTrigger =
        consumedTrigger ?? await deviceAdmin.takeStashedSleepLockTrigger();
    final nativeTriggered =
        stashedTrigger != null ||
        (widget.hasPendingNativeSleepLock?.call() ?? false);
    final triggerMs = (stashedTrigger?['triggeredAtMs'] as num?)?.toInt();
    final triggeredAt = (triggerMs != null && triggerMs > 0)
        ? DateTime.fromMillisecondsSinceEpoch(triggerMs)
        : null;
    if (nativeTriggered) {
      widget.onRecoverSleepLock(true, triggeredAt);
    } else if (savedSession != null && savedSession.active) {
      widget.onRecoverSleepLock(false, null);
    } else if (snapshotActive) {
      widget.onRecoverSleepLock(false, snapshotStart);
    } else {
      widget.onAuthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SleeplyColors.primary,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: SleeplyDecorations.hardShadowCard(
                      context,
                      color: SleeplyColors.surface,
                      borderRadius: SleeplyDecorations.asymmetricFrameRadius,
                      shadowOffset: 2,
                    ),
                    child: Image.asset(
                      'assets/images/sleeply_logo.png',
                      width: 120,
                      height: 120,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Sleeply',
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: SleeplyColors.ink,
                        ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pengatur Jadwal Tidur, Jamendo Music & Pengunci Layar Otomatis',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SleeplyColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: SleeplyColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: SleeplyColors.ink, width: 1.5),
                      boxShadow: const [
                        BoxShadow(
                          color: SleeplyColors.shadowInk,
                          offset: Offset(2, 2),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: SleeplyColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            _statusText,
                            style: const TextStyle(
                              color: SleeplyColors.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
