import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/history_provider.dart';
import '../../providers/report_provider.dart';
import '../../providers/sleep_session_provider.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../../utils/date_formatters.dart';
import '../../utils/sleep_validators.dart';
import '../sleeply_button.dart';
import '../sleeply_card.dart';
import '../sleeply_toast.dart';

Future<void> showMathUnlockModal(
  BuildContext context, {
  required VoidCallback onExitSleepLock,
  required VoidCallback onResumeSleepLockAfterSnooze,
}) async {
  final sessionProv = context.read<SleepSessionProvider>();
  sessionProv.generateNewMathChallenge();

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _MathUnlockDialog(
      onExitSleepLock: onExitSleepLock,
      onResumeSleepLockAfterSnooze: onResumeSleepLockAfterSnooze,
    ),
  );
}

class _MathUnlockDialog extends StatefulWidget {
  const _MathUnlockDialog({
    required this.onExitSleepLock,
    required this.onResumeSleepLockAfterSnooze,
  });

  final VoidCallback onExitSleepLock;
  final VoidCallback onResumeSleepLockAfterSnooze;

  @override
  State<_MathUnlockDialog> createState() => _MathUnlockDialogState();
}

class _MathUnlockDialogState extends State<_MathUnlockDialog> {
  final _ansCtrl = TextEditingController();
  bool _wrongAnswer = false;
  bool _solved = false;
  bool _showCorrectTime = false;
  String? _correctedStartHHMM;

  @override
  void dispose() {
    _ansCtrl.dispose();
    super.dispose();
  }

  void _verify() {
    final session = context.read<SleepSessionProvider>();
    final parsed = int.tryParse(_ansCtrl.text.trim());
    if (parsed != session.mathAnswer) {
      // Jawaban salah: tampilkan error sekaligus ganti dengan soal baru.
      session.generateNewMathChallenge();
      _ansCtrl.clear();
      setState(() => _wrongAnswer = true);
      return;
    }
    setState(() {
      _wrongAnswer = false;
      _solved = true;
    });
  }

  Future<void> _pickCorrectedStartTime(String defaultBed) async {
    final parts = (_correctedStartHHMM ?? defaultBed)
        .split(':')
        .map(int.parse)
        .toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
    );
    if (picked == null) return;
    setState(() {
      _correctedStartHHMM =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SleepSessionProvider>();
    final uid = context.read<AuthProvider>().user?.uid ?? 'local-user';
    final historyProv = context.read<HistoryProvider>();
    final reportProv = context.read<ReportProvider>();

    final elapsed = session.elapsedMinutes;
    final isOvertime = SleepValidators.isOvertimeCancel(elapsed);
    final isRecordable = SleepValidators.isRecordableSleepSession(elapsed);
    final elapsedLabel = DateFormatters.formatMinsToHM(elapsed);
    final defaultBed = session.activeSession?.bedtime ?? '22:30';
    final nowHM = DateFormatters.formatHHMM(DateTime.now());
    final previewMins = _correctedStartHHMM != null
        ? SleepValidators.calculateMinutesBetweenTimes(
            _correctedStartHHMM!,
            nowHM,
          )
        : elapsed;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SleeplyCard(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: SleeplyColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: SleeplyColors.ink, width: 1.5),
                    ),
                    child: const Icon(
                      LucideIcons.calculator,
                      color: SleeplyColors.ink,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pembatalan Darurat',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontSize: 19),
                ),
                const SizedBox(height: 4),
                Text(
                  'Jawab soal matematika berikut untuk membatalkan sesi tidur secara sadar.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: SleeplyColors.accentYellow.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: SleeplyColors.ink.withValues(alpha: 0.25),
                    ),
                  ),
                  child: const Text(
                    'Catatan: sesi tidur di bawah 15 menit tidak dihitung dan tidak disimpan sebagai catatan tidur.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                DashedBorderBox(
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  child: Text(
                    session.mathQuestion,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 24,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ansCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  enabled: !_solved,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Masukkan jawaban...',
                  ),
                ),
                if (_wrongAnswer) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Jawaban salah! Soal baru telah dibuat. Layar tetap terkunci agar kamu istirahat.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SleeplyColors.dangerFg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (!_solved)
                  Row(
                    children: [
                      Expanded(
                        child: SleeplyPillButton(
                          label: 'Tetap Tidur',
                          backgroundColor: SleeplyDecorations.cardSurface(
                            context,
                          ),
                          foregroundColor: SleeplyDecorations.inkColor(context),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SleeplyPillButton(
                          label: 'Buka Kunci',
                          onPressed: _verify,
                        ),
                      ),
                    ],
                  )
                else ...[
                  const DashedDivider(),
                  const SizedBox(height: 12),
                  if (isOvertime) ...[
                    // BB-05 Kondisi A: Lembur (< 60 menit)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SleeplyColors.accentYellow.withValues(
                          alpha: 0.25,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: SleeplyColors.ink.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sesi tidur baru berjalan $elapsedLabel',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isRecordable
                                ? 'Pilih tunda 60 menit atau batalkan sesi dengan durasi aktual $elapsedLabel yang akan disimpan ke Riwayat.'
                                : 'Pilih tunda 60 menit atau batalkan sesi. Karena masih di bawah 15 menit, sesi ini tidak akan disimpan ke Riwayat.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SleeplyPillButton(
                      label: 'Tunda 60 Menit',
                      onPressed: () async {
                        await session.snoozeSleepSession60Minutes(
                          onResumeSleepLock:
                              widget.onResumeSleepLockAfterSnooze,
                        );
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          widget.onExitSleepLock();
                          showSleeplyToast(context, 'Sesi ditunda 60 menit');
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    SleeplyPillButton(
                      label: isRecordable
                          ? 'Batalkan Sesi ($elapsedLabel)'
                          : 'Batalkan Sesi ($elapsedLabel • tidak dicatat)',
                      backgroundColor: SleeplyColors.primary,
                      foregroundColor: SleeplyColors.ink,
                      onPressed: () async {
                        final rec = await session
                            .cancelSessionWithActualDuration(
                              uid: uid,
                              historyProvider: historyProv,
                              reportProvider: reportProv,
                            );
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          widget.onExitSleepLock();
                          showSleeplyToast(
                            context,
                            rec != null
                                ? 'Sesi dibatalkan (${rec.durationLabel}) & dicatat sebagai Dibatalkan'
                                : 'Sesi dibatalkan ($elapsedLabel) • tidak dicatat sebagai tidur',
                          );
                        }
                      },
                    ),
                  ] else ...[
                    // BB-11 Kondisi B: Bangun Lebih Awal (>= 60 menit)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SleeplyColors.accentBlue.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: SleeplyColors.ink.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sesi tidur sudah berjalan ${DateFormatters.formatMinsToHM(elapsed)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Simpan durasi nyata sekarang atau koreksi jam mulai jika ketiduran lebih awal.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (_showCorrectTime) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: SleeplyDecorations.softCreamSurface(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: SleeplyColors.ink.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Jam Mulai Tidur Sebenarnya',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => _pickCorrectedStartTime(defaultBed),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: SleeplyDecorations.cardSurface(
                                    context,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: SleeplyColors.ink,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  _correctedStartHHMM ?? defaultBed,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Estimasi total durasi: ${DateFormatters.formatMinsToHM(previewMins)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: SleeplyColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SleeplyPillButton(
                      label: 'Akhiri & Simpan Sesi Tidur',
                      onPressed: () async {
                        final rec = await session.saveEarlyWakeSession(
                          uid: uid,
                          historyProvider: historyProv,
                          reportProvider: reportProv,
                          correctedStartHHMM: _showCorrectTime
                              ? _correctedStartHHMM
                              : null,
                        );
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          widget.onExitSleepLock();
                          showSleeplyToast(
                            context,
                            'Sesi tidur (${rec.durationLabel}) disimpan ke Riwayat',
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    SleeplyPillButton(
                      label: 'Koreksi Jam Mulai',
                      backgroundColor: SleeplyDecorations.cardSurface(context),
                      foregroundColor: SleeplyDecorations.inkColor(context),
                      onPressed: () => setState(() {
                        _showCorrectTime = !_showCorrectTime;
                        _correctedStartHHMM ??= defaultBed;
                      }),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
