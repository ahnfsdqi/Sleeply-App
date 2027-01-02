import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../services/audio_service.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/modals/math_unlock_modal.dart';

class SleepLockScreen extends StatefulWidget {
  const SleepLockScreen({
    super.key,
    required this.onWakeTimeArrived,
    required this.onExitToDashboard,
    required this.onResumeAfterSnooze,
  });

  final VoidCallback onWakeTimeArrived;
  final VoidCallback onExitToDashboard;
  final VoidCallback onResumeAfterSnooze;

  @override
  State<SleepLockScreen> createState() => _SleepLockScreenState();
}

class _SleepLockScreenState extends State<SleepLockScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final schedProv = context.read<ScheduleProvider>();
      final settings = context.read<SettingsProvider>().settings;
      final track = schedProv.getActiveSleepTrack(settings);

      context.read<SleepAudioService>().playItunesTrack(
        track,
        context: 'sleep-lock',
        loop: false,
        fadeIn: true,
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Pastikan mode imersif tetap aktif saat aplikasi kembali ke depan.
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Kembalikan mode layar normal saat sesi Sleep Lock berakhir.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final schedProv = context.watch<ScheduleProvider>();
    final sessionProv = context.watch<SleepSessionProvider>();
    final audio = context.watch<SleepAudioService>();

    final track = schedProv.getActiveSleepTrack(settings);
    // Kartu musik hanya tampil selama musik tidur benar-benar sedang
    // diputar. Begitu lagu selesai (1x putar) atau berhenti, kartu
    // disembunyikan otomatis agar layar kunci tetap bersih.
    final isMusicPlaying = audio.isPlaying(track.id, 'sleep-lock');

    final waketime =
        sessionProv.activeSession?.waketime ??
        schedProv.activeSchedule?.waketime ??
        '05:30';

    final now = DateTime.now();
    final clockStr = DateFormatters.formatHHMM(now);
    final dateStr = DateFormatters.formatFullIndonesianDate(now);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        // Navigasi keluar hanya lewat soal matematika atau alarm bangun.
        if (didPop) return;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF07080D),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // BACKGROUND SLEEP LOCK
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.4, -0.5),
                  radius: 1.2,
                  colors: [
                    Color(0xFF312E81),
                    Color(0xFF1E1B4B),
                    Color(0xFF090A0F),
                  ],
                ),
              ),
            ),

            // BACKGROUND BLUR
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(color: Colors.black.withValues(alpha: 0.72)),
            ),

            // MAIN CONTENT
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // CLOCK AND DATE
                        Column(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.lock,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),

                            const SizedBox(height: 12),

                            Text(
                              clockStr,
                              style: const TextStyle(
                                fontSize: 72,
                                height: 1.0,
                                fontWeight: FontWeight.w300,
                                color: Colors.white,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),

                            const SizedBox(height: 6),

                            Text(
                              dateStr,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),

                        // SLEEP STATUS AND MUSIC
                        Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  LucideIcons.moon,
                                  size: 14,
                                  color: Color(0xFFA79BFF),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Sleep Lock Aktif',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // WAKE ALARM
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.09),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.bell,
                                    size: 14,
                                    color: SleeplyColors.accentYellow,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Alarm Bangun $waketime',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // CURRENT SLEEP MUSIC (hanya selama diputar)
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 350),
                              switchInCurve: Curves.easeOut,
                              switchOutCurve: Curves.easeIn,
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                              child: isMusicPlaying
                                  ? Padding(
                                      key: const ValueKey(
                                        'sleep-lock-music-card',
                                      ),
                                      padding: const EdgeInsets.only(top: 14),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.08,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.14,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                color: SleeplyColors.primary,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: Colors.white24,
                                                ),
                                              ),
                                              child: const Icon(
                                                LucideIcons.music,
                                                size: 16,
                                                color: SleeplyColors.ink,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'MUSIK TIDUR BERJALAN',
                                                    style: TextStyle(
                                                      fontSize: 9.5,
                                                      fontWeight: FontWeight.w800,
                                                      letterSpacing: 0.8,
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.55,
                                                          ),
                                                    ),
                                                  ),
                                                  Text(
                                                    track.title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w800,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  Text(
                                                    track.isOffline
                                                        ? 'Offline · Diputar lokal tanpa internet'
                                                        : audio.isOfflineFallback
                                                        ? '${track.title} - Mode Offline (Relaksasi Lokal)'
                                                        : '${track.artist} - Jamendo Music',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.65,
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(
                                      key: ValueKey(
                                        'sleep-lock-music-card-hidden',
                                      ),
                                    ),
                            ),
                          ],
                        ),

                        // EMERGENCY BUTTON
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => showMathUnlockModal(
                              context,
                              onExitSleepLock: widget.onExitToDashboard,
                              onResumeSleepLockAfterSnooze:
                                  widget.onResumeAfterSnooze,
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(46),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.09,
                              ),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              LucideIcons.shieldAlert,
                              size: 16,
                              color: SleeplyColors.primary,
                            ),
                            label: const Text(
                              'Batalkan Sesi (Darurat)',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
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
      ),
    );
  }
}
