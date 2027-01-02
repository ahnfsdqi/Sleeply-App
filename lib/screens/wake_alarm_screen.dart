import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/sleeply_toast.dart';

/// Layar alarm bangun penuh gaya alarm Android: latar hitam dengan gradasi
/// ungu gelap di bagian atas, jam saat ini, tanggal lokal, dan tombol
/// "Matikan Alarm" untuk menghentikan suara sekaligus mencatat sesi tidur.
class WakeAlarmScreen extends StatefulWidget {
  const WakeAlarmScreen({
    super.key,
    required this.onDismissed,
  });

  final VoidCallback onDismissed;

  @override
  State<WakeAlarmScreen> createState() => _WakeAlarmScreenState();
}

class _WakeAlarmScreenState extends State<WakeAlarmScreen> {
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
    // Pastikan nada alarm berbunyi terus-menerus (LoopMode.one) segera
    // setelah layar alarm tampil, sampai "Matikan Alarm" ditekan.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SleepSessionProvider>().ensureWakeAlarmRinging(
        settings: context.read<SettingsProvider>().settings,
        activeSchedule: context.read<ScheduleProvider>().activeSchedule,
      );
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _dismissAlarm() async {
    if (_dismissing) return;
    setState(() => _dismissing = true);

    final session = context.read<SleepSessionProvider>();
    final scheduleProvider = context.read<ScheduleProvider>();
    final auth = context.read<AuthProvider>();
    final historyProvider = context.read<HistoryProvider>();
    final reportProvider = context.read<ReportProvider>();

    await session.dismissWakeAlarmAndSave(
      uid: auth.user?.uid ?? 'local-user',
      historyProvider: historyProvider,
      reportProvider: reportProvider,
      activeSchedule: scheduleProvider.activeSchedule,
    );

    if (!mounted) return;
    showSleeplyToast(
      context,
      'Alarm dimatikan • Sesi tidur selesai & tercatat di Riwayat',
    );
    widget.onDismissed();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF030307),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -160,
            left: -80,
            right: -80,
            height: 480,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.35),
                    radius: 0.95,
                    colors: [
                      SleeplyColors.deepPurple.withValues(alpha: 0.55),
                      const Color(0xFF2A1B5E).withValues(alpha: 0.32),
                      const Color(0xFF030307).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: 24),
                          Text(
                            'Alarm',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.4,
                              color: Colors.white.withValues(alpha: 0.68),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            DateFormatters.formatHHMM(_now),
                            style: const TextStyle(
                              fontSize: 88,
                              height: 1.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -2,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            DateFormatters.formatShortIndonesianDate(_now),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.68),
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        button: true,
                        label: 'Matikan Alarm',
                        child: GestureDetector(
                          onTap: _dismissing ? null : _dismissAlarm,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 212,
                            height: 212,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF0D0D14),
                              border: Border.all(
                                color: const Color(0xFF262636),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: SleeplyColors.accentPurple
                                      .withValues(alpha: 0.28),
                                  blurRadius: 44,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 168,
                              height: 168,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFF8B7AEF),
                                    Color(0xFF5B48C4),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: SleeplyColors.accentPurple
                                        .withValues(alpha: 0.45),
                                    blurRadius: 26,
                                  ),
                                ],
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Matikan Alarm',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
