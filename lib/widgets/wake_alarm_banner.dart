import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/sleep_record.dart';
import '../theme/sleeply_theme.dart';
import 'sleeply_button.dart';

/// Banner/dialog alarm bangun yang tampil di atas Dashboard setelah
/// SleepLockScreen otomatis keluar saat jam bangun tiba.
class WakeAlarmBanner extends StatelessWidget {
  const WakeAlarmBanner({
    super.key,
    required this.record,
    required this.snoozeMinutes,
    required this.repeatLabel,
    required this.onDismiss,
    required this.onSnooze,
  });

  final SleepRecord? record;
  final int snoozeMinutes;
  final String repeatLabel;
  final Future<void> Function() onDismiss;
  final Future<void> Function() onSnooze;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.72),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF2B2360), Color(0xFF12102A)],
                    ),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: SleeplyColors.accentPurple.withValues(
                          alpha: 0.35,
                        ),
                        blurRadius: 32,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: SleeplyColors.accentYellow,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                          child: const Icon(
                            LucideIcons.sunrise,
                            size: 28,
                            color: SleeplyColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Selamat Pagi! Alarm Bangun Tiba',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        record != null
                            ? 'Durasi tidur ${record!.durationLabel} telah tercatat di Riwayat & Laporan Harian.'
                            : 'Sesi tidur selesai. Musik tidur dihentikan dan alarm bangun berbunyi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Alarm diulang $repeatLabel • Tunda $snoozeMinutes menit',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: SleeplyColors.accentYellow.withValues(
                            alpha: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SleeplyPillButton(
                        label: 'Matikan Alarm',
                        icon: LucideIcons.bellOff,
                        backgroundColor: SleeplyColors.accentYellow,
                        foregroundColor: SleeplyColors.ink,
                        withHardShadow: true,
                        minHeight: 50,
                        onPressed: () {
                          onDismiss();
                        },
                      ),
                      const SizedBox(height: 10),
                      SleeplyPillButton(
                        label: 'Tunda $snoozeMinutes Menit',
                        icon: LucideIcons.timer,
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                        minHeight: 44,
                        onPressed: () {
                          onSnooze();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
