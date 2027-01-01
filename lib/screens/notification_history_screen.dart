import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/sleep_notification_log.dart';
import '../providers/notification_log_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';

class NotificationHistoryScreen extends StatelessWidget {
  const NotificationHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final logs = context.watch<NotificationLogProvider>().logs;

    return Scaffold(
      body: SleeplyTexturedBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Row(
                      children: [
                        SleeplyIconCircleButton(
                          icon: LucideIcons.arrowLeft,
                          semanticLabel: 'Kembali ke Beranda',
                          backgroundColor: SleeplyDecorations.cardSurface(
                            context,
                          ),
                          withHardShadow: true,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Riwayat Notifikasi',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                logs.isEmpty
                                    ? 'Belum ada aktivitas Sleep Lock tercatat.'
                                    : '${logs.length} aktivitas Sleep Lock tercatat.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (logs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: SleeplyColors.accentBlue.withValues(
                            alpha: 0.16,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: SleeplyDecorations.borderColor(context),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              LucideIcons.info,
                              size: 15,
                              color: SleeplyColors.accentBlue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Geser kartu ke samping untuk menghapus riwayat',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: SleeplyDecorations.inkColor(
                                        context,
                                      ),
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Expanded(
                    child: logs.isEmpty
                        ? const _EmptyNotificationHistory()
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                            itemCount: logs.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final log = logs[index];
                              return Dismissible(
                                key: ValueKey('notification-log-${log.id}'),
                                direction: DismissDirection.horizontal,
                                dismissThresholds: const {
                                  DismissDirection.horizontal: 0.35,
                                },
                                background: _DismissBackground(
                                  alignment: Alignment.centerLeft,
                                ),
                                secondaryBackground: _DismissBackground(
                                  alignment: Alignment.centerRight,
                                ),
                                onDismissed: (_) async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  await context
                                      .read<NotificationLogProvider>()
                                      .deleteLog(log.id);
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Riwayat notifikasi dihapus',
                                      ),
                                    ),
                                  );
                                },
                                child: _NotificationLogCard(log: log),
                              );
                            },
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

class _EmptyNotificationHistory extends StatelessWidget {
  const _EmptyNotificationHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SleeplyCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: SleeplyDecorations.softCreamSurface(context),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: SleeplyDecorations.borderColor(context),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  LucideIcons.bellOff,
                  size: 26,
                  color: SleeplyDecorations.mutedColor(context),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Belum ada riwayat notifikasi',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                'Log Sleep Lock On, Selesai, dan Dibatalkan akan tampil di sini.',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 12, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DismissBackground extends StatelessWidget {
  const _DismissBackground({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final alignRight = alignment == Alignment.centerRight;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFFF5A5F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SleeplyColors.ink, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (alignRight) ...[
            const Text(
              'Hapus Riwayat',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.trash2,
              size: 18,
              color: Colors.white,
            ),
          ] else ...[
            const Icon(
              LucideIcons.trash2,
              size: 18,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            const Text(
              'Hapus Riwayat',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationLogCard extends StatelessWidget {
  const _NotificationLogCard({required this.log});

  final SleepNotificationLog log;

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(log.type);
    final timestamp = log.dateTime;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: SleeplyDecorations.cardSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SleeplyDecorations.borderColor(context),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: SleeplyDecorations.shadowColor(context),
            offset: const Offset(2, 2),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: style.color,
              shape: BoxShape.circle,
              border: Border.all(color: SleeplyColors.ink, width: 1.3),
            ),
            child: Icon(style.icon, size: 15, color: style.foreground),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: style.color.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: SleeplyColors.ink,
                          width: 1.1,
                        ),
                      ),
                      child: Text(
                        log.statusLabel,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: style.foreground,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        DateFormatters.formatHHMM(timestamp),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  log.message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        height: 1.28,
                        color: SleeplyDecorations.inkColor(context),
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormatters.formatRecordDateLabel(timestamp),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  _LogStyle _styleFor(SleepNotificationType type) {
    switch (type) {
      case SleepNotificationType.sleepLockOn:
        return const _LogStyle(
          icon: LucideIcons.lock,
          color: SleeplyColors.accentBlue,
          foreground: SleeplyColors.ink,
        );
      case SleepNotificationType.sleepLockCompleted:
        return const _LogStyle(
          icon: LucideIcons.circleCheck,
          color: SleeplyColors.catGreen,
          foreground: SleeplyColors.ink,
        );
      case SleepNotificationType.sleepLockCancelled:
        return const _LogStyle(
          icon: LucideIcons.circleX,
          color: SleeplyColors.accentYellow,
          foreground: SleeplyColors.ink,
        );
      case SleepNotificationType.bedtimeReminder:
        return const _LogStyle(
          icon: LucideIcons.bellRing,
          color: SleeplyColors.accentYellow,
          foreground: SleeplyColors.ink,
        );
    }
  }
}

class _LogStyle {
  const _LogStyle({
    required this.icon,
    required this.color,
    required this.foreground,
  });

  final IconData icon;
  final Color color;
  final Color foreground;
}
