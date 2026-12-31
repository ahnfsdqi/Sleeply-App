import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../services/device_admin_service.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../widgets/sleeply_mascot.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onAuthenticated,
    required this.onUnauthenticated,
    required this.onRecoverSleepLock,
    required this.onRecoverWakeAlarm,
    this.hasPendingNativeSleepLock,
  });

  final VoidCallback onAuthenticated;
  final VoidCallback onUnauthenticated;
  final void Function(bool nativeTriggered) onRecoverSleepLock;
  final void Function(Map<String, dynamic> trigger) onRecoverWakeAlarm;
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

    // Alarm bangun native lebih diprioritaskan: keluar dari Sleep Lock dan
    // catat sesi tidur yang sedang berjalan, bukan mengunci ulang layar.
    final wakeTrigger =
        await deviceAdmin.consumeWakeAlarmTrigger() ??
        await deviceAdmin.takeStashedWakeAlarmTrigger();
    if (wakeTrigger != null) {
      // Buang salinan tersisa agar tidak memicu alarm bangun dua kali.
      await deviceAdmin.takeStashedWakeAlarmTrigger();
      widget.onRecoverWakeAlarm(wakeTrigger);
      return;
    }

    final consumedTrigger = await deviceAdmin.consumeSleepLockTrigger();
    final stashedTrigger = consumedTrigger ??
        await deviceAdmin.takeStashedSleepLockTrigger();
    final nativeTriggered =
        stashedTrigger != null ||
        (widget.hasPendingNativeSleepLock?.call() ?? false);
    if ((savedSession != null && savedSession.active) || nativeTriggered) {
      widget.onRecoverSleepLock(nativeTriggered);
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
                    child: const SleeplyMascot(size: 96),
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
