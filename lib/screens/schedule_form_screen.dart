import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/sleep_schedule.dart';
import '../providers/auth_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/sleep_validators.dart';
import '../widgets/modals/sleep_lock_permission_modal.dart';
import '../widgets/modals/sleep_music_picker_modal.dart';
import '../widgets/modals/wake_alarm_picker_modal.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_toast.dart';

class ScheduleFormScreen extends StatefulWidget {
  const ScheduleFormScreen({
    super.key,
    this.editingSchedule,
  });

  final SleepSchedule? editingSchedule;

  @override
  State<ScheduleFormScreen> createState() => _ScheduleFormScreenState();
}

class _ScheduleFormScreenState extends State<ScheduleFormScreen> {
  late TextEditingController _labelCtrl;
  late String _bedtime;
  late String _waketime;
  late List<String> _selectedDays;
  late String _sleepMusicId;
  late String _wakeMusicId;

  String? _labelError;
  String? _daysError;
  String? _generalError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingSchedule;
    final settings = context.read<SettingsProvider>().settings;

    _labelCtrl = TextEditingController(text: edit?.label ?? '');
    _bedtime = edit?.bedtime ?? '22:30';
    _waketime = edit?.waketime ?? '05:30';
    _selectedDays = edit != null
        ? List<String>.from(edit.days)
        : ['Sen', 'Sel', 'Rab', 'Kam', 'Jum'];
    _sleepMusicId = edit?.sleepMusicId ?? settings.defaultSleepMusicId;
    _wakeMusicId = edit?.wakeMusicId ?? settings.defaultWakeAlarmId;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isBedtime}) async {
    final current = isBedtime ? _bedtime : _waketime;
    final parts = current.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
    );
    if (picked == null) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isBedtime) {
        _bedtime = formatted;
      } else {
        _waketime = formatted;
      }
      _generalError = null;
    });
  }

  Future<void> _saveForm() async {
    setState(() {
      _labelError = SleepValidators.validateScheduleLabel(_labelCtrl.text);
      _daysError = SleepValidators.validateScheduleDays(_selectedDays);
      _generalError = SleepValidators.validateScheduleTimes(_bedtime, _waketime);
    });

    if (_labelError != null || _daysError != null || _generalError != null) {
      return;
    }

    setState(() => _isSaving = true);
    final uid = context.read<AuthProvider>().user?.uid ?? 'local-user';
    final settings = context.read<SettingsProvider>().settings;
    final schedProv = context.read<ScheduleProvider>();

    final candidate = SleepSchedule(
      id: widget.editingSchedule?.id ??
          'sch-${DateTime.now().millisecondsSinceEpoch}',
      label: _labelCtrl.text.trim(),
      bedtime: _bedtime,
      waketime: _waketime,
      days: _selectedDays,
      sleepMusicId: _sleepMusicId,
      wakeMusicId: _wakeMusicId,
      active: widget.editingSchedule?.active ?? true,
    );

    // Jadwal aktif memerlukan izin overlay + Device Admin agar Sleep Lock
    // otomatis dapat mengunci layar dan menampilkan Sleep Well.
    if (candidate.active) {
      final permissionsGranted = await ensureSleepLockPermissions(context);
      if (!mounted) return;
      if (!permissionsGranted) {
        setState(() => _isSaving = false);
        showSleeplyToast(
          context,
          'Izin Sleep Lock belum lengkap. Aktifkan Device Admin dan izin tampil di atas aplikasi lain.',
        );
        return;
      }
    }

    final err = await schedProv.saveSchedule(
      uid: uid,
      schedule: candidate,
      settings: settings,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (err != null) {
      setState(() => _generalError = err);
      showSleeplyToast(context, err);
      return;
    }

    showSleeplyToast(
      context,
      widget.editingSchedule != null
          ? 'Jadwal tidur diperbarui di Cloud Firestore'
          : 'Jadwal tidur baru disimpan ke Cloud Firestore',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final schedProv = context.watch<ScheduleProvider>();
    final sleepTrack = schedProv.getTrackById(_sleepMusicId);
    final wakeTone = schedProv.getWakeToneById(_wakeMusicId);
    final isEdit = widget.editingSchedule != null;

    return Scaffold(
      body: SleeplyTexturedBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Row(
                      children: [
                        SleeplyIconCircleButton(
                          icon: LucideIcons.arrowLeft,
                          semanticLabel: 'Kembali ke Jadwal Tidur',
                          backgroundColor:
                              SleeplyDecorations.cardSurface(context),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEdit
                                    ? 'Edit Jadwal Tidur'
                                    : 'Tambah Jadwal Tidur',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontSize: 20),
                              ),
                              Text(
                                'Atur jam tidur, musik pengantar tidur & nada alarm bangun.',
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
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                      children: [
                        SleeplyCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Label Jadwal',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _labelCtrl,
                                decoration: const InputDecoration(
                                  hintText: 'Contoh: Jadwal Kuliah, Akhir Pekan',
                                ),
                              ),
                              if (_labelError != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _labelError!,
                                  style: const TextStyle(
                                    color: SleeplyColors.dangerFg,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _TimePickerBox(
                                      label: 'Jam Tidur',
                                      value: _bedtime,
                                      onTap: () => _pickTime(isBedtime: true),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _TimePickerBox(
                                      label: 'Jam Bangun',
                                      value: _waketime,
                                      onTap: () => _pickTime(isBedtime: false),
                                    ),
                                  ),
                                ],
                              ),
                              if (_generalError != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: SleeplyColors.dangerBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: SleeplyColors.dangerFg,
                                    ),
                                  ),
                                  child: Text(
                                    _generalError!,
                                    style: const TextStyle(
                                      color: SleeplyColors.dangerFg,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        SleeplyCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    LucideIcons.moon,
                                    size: 14,
                                    color: SleeplyColors.primary,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Musik Tidur (Jamendo)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: SleeplyColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              InkWell(
                                onTap: () async {
                                  final picked =
                                      await showSleepMusicPickerModal(
                                    context,
                                    selectedTrackId: _sleepMusicId,
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _sleepMusicId = picked);
                                  }
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: SleeplyDecorations.softCreamSurface(
                                      context,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: SleeplyDecorations.borderColor(
                                        context,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: Color(sleepTrack.coverColorHex),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: SleeplyColors.ink,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          LucideIcons.music,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              sleepTrack.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(fontSize: 14),
                                            ),
                                            Text(
                                              sleepTrack.artist,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(fontSize: 12),
                                            ),
                                            const Text(
                                              'Ketuk untuk pilih & dengarkan lagu',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: SleeplyColors.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: SleeplyColors.accentYellow,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: SleeplyColors.ink,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          LucideIcons.chevronRight,
                                          size: 16,
                                          color: SleeplyColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const DashedDivider(),
                              const SizedBox(height: 14),
                              const Row(
                                children: [
                                  Icon(
                                    LucideIcons.alarmClock,
                                    size: 14,
                                    color: SleeplyColors.accentBlue,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Nada Alarm',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: SleeplyColors.accentBlue,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              InkWell(
                                onTap: () async {
                                  final picked = await showWakeAlarmPickerModal(
                                    context,
                                    selectedToneId: _wakeMusicId,
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _wakeMusicId = picked);
                                  }
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: SleeplyDecorations.softCreamSurface(
                                      context,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: SleeplyDecorations.borderColor(
                                        context,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: Color(wakeTone.bgColorHex),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: SleeplyColors.ink,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Icon(
                                          alarmToneIcon(wakeTone.iconKey),
                                          color: Color(wakeTone.fgColorHex),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              wakeTone.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(fontSize: 13.5),
                                            ),
                                            Text(
                                              wakeTone.subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(fontSize: 11.5),
                                            ),
                                            const Text(
                                              'Ketuk untuk pilih & dengarkan nada alarm',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: SleeplyColors.accentBlue,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: SleeplyColors.accentYellow,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: SleeplyColors.ink,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          LucideIcons.chevronRight,
                                          size: 16,
                                          color: SleeplyColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        SleeplyCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hari Aktif',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: SleepSchedule.allDays.map((day) {
                                  final selected = _selectedDays.contains(day);
                                  return InkWell(
                                    onTap: () {
                                      setState(() {
                                        if (selected) {
                                          _selectedDays.remove(day);
                                        } else {
                                          _selectedDays.add(day);
                                        }
                                        _daysError = null;
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? SleeplyColors.primary
                                            : SleeplyDecorations.cardSurface(
                                                context,
                                              ),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: selected
                                              ? SleeplyColors.ink
                                              : SleeplyDecorations.borderColor(
                                                  context,
                                                ).withValues(alpha: 0.35),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        day,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: selected
                                              ? SleeplyColors.ink
                                              : SleeplyDecorations.mutedColor(
                                                  context,
                                                ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              if (_daysError != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _daysError!,
                                  style: const TextStyle(
                                    color: SleeplyColors.dangerFg,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: SleeplyPillButton(
                                label: 'Batal',
                                backgroundColor:
                                    SleeplyDecorations.cardSurface(context),
                                foregroundColor:
                                    SleeplyDecorations.inkColor(context),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SleeplyPillButton(
                                label: 'Simpan Jadwal',
                                isLoading: _isSaving,
                                withHardShadow: true,
                                onPressed: _saveForm,
                              ),
                            ),
                          ],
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

class _TimePickerBox extends StatelessWidget {
  const _TimePickerBox({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: SleeplyDecorations.cardSurface(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: SleeplyDecorations.borderColor(context),
                width: 1.5,
              ),
            ),
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ),
        ),
      ],
    );
  }
}
