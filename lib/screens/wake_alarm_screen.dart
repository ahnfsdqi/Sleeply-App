import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/modals/wake_alarm_picker_modal.dart';
import '../widgets/sleeply_toast.dart';

class WakeAlarmScreen extends StatelessWidget {
  const WakeAlarmScreen({
    super.key,
    required this.onDismissed,
    required this.onSnoozed,
  });

  final VoidCallback onDismissed;
  final VoidCallback onSnoozed;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SleepSessionProvider>();
    final schedProv = context.watch<ScheduleProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final uid = context.read<AuthProvider>().user?.uid ?? 'local-user';
    final historyProv = context.read<HistoryProvider>();
    final reportProv = context.read<ReportProvider>();

    final activeSched = schedProv.activeSchedule;
    final wakeTone = schedProv.getActiveWakeTone(settings);
    final wakeClock = activeSched?.waketime ?? '05:30';
    final dateStr = DateFormatters.formatFullIndonesianDate(DateTime.now());
    final snoozeMins = session.activeWakeSnoozeMinutes;

    return Scaffold(
      backgroundColor: const Color(0xFF05050A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -100,
            left: 0,
            right: 0,
            height: 340,
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.75,
                  colors: [
                    SleeplyColors.accentPurple.withValues(alpha: 0.48),
                    SleeplyColors.accentBlue.withValues(alpha: 0.22),
                    const Color(0xFF05050A).withValues(alpha: 0.0),
                  ],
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
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.alarmClock,
                                  size: 14,
                                  color: Color(0xFFA79BFF),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Alarm Sleeply',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            wakeClock,
                            style: const TextStyle(
                              fontSize: 72,
                              height: 1.0,
                              fontWeight: FontWeight.w800,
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
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: Color(wakeTone.bgColorHex),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    alarmToneIcon(wakeTone.iconKey),
                                    size: 12,
                                    color: Color(wakeTone.fgColorHex),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    wakeTone.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            settings.wakeAlarmEnabled
                                ? 'Tunda ${snoozeMins}m - Ulang ${settings.repeatLabel}'
                                : 'Nada Alarm: Nonaktif',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.48),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _SnoozeCircleBtn(
                            icon: LucideIcons.minus,
                            label: 'Kurangi durasi tunda 1 menit',
                            onTap: () => session.adjustActiveWakeSnooze(-1),
                          ),
                          const SizedBox(width: 12),
                          InkWell(
                            onTap: () async {
                              await session.snoozeWakeAlarm(
                                onSnoozeExpired: () {
                                  session.triggerSnoozedWakeAlarm(
                                    settings: settings,
                                    activeSchedule: activeSched,
                                    onAutoStoppedUnattended: onDismissed,
                                  );
                                },
                              );
                              if (context.mounted) {
                                showSleeplyToast(
                                  context,
                                  'Alarm ditunda selama $snoozeMins menit',
                                );
                                onSnoozed();
                              }
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 168,
                                minHeight: 48,
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Text(
                                'Tunda $snoozeMins Menit',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          _SnoozeCircleBtn(
                            icon: LucideIcons.plus,
                            label: 'Tambah durasi tunda 1 menit',
                            onTap: () => session.adjustActiveWakeSnooze(1),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () async {
                          await session.dismissWakeAlarmAndSave(
                            uid: uid,
                            historyProvider: historyProv,
                            reportProvider: reportProv,
                            activeSchedule: activeSched,
                          );
                          if (context.mounted) {
                            showSleeplyToast(
                              context,
                              'Selamat pagi! Sesi tidur selesai & tercatat di Riwayat.',
                            );
                            onDismissed();
                          }
                        },
                        child: SizedBox(
                          width: 156,
                          height: 156,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 156,
                                height: 156,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: SleeplyColors.accentPurple
                                      .withValues(alpha: 0.16),
                                  border: Border.all(
                                    color: SleeplyColors.accentPurple
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                              ),
                              Container(
                                width: 132,
                                height: 132,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: SleeplyColors.accentPurple
                                      .withValues(alpha: 0.26),
                                  border: Border.all(
                                    color: const Color(0xFFA79BFF)
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                              Container(
                                width: 108,
                                height: 108,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF8B7AEF),
                                      Color(0xFF6351D4),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: SleeplyColors.accentPurple
                                          .withValues(alpha: 0.55),
                                      blurRadius: 30,
                                    ),
                                  ],
                                ),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      LucideIcons.bellOff,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Matikan\nAlarm',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.15,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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

class _SnoozeCircleBtn extends StatelessWidget {
  const _SnoozeCircleBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    );
  }
}
