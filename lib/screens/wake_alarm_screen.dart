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
/// ungu gelap di bagian atas, jam saat ini, tanggal lokal, dan geseran
/// "Slide to Unlock" untuk menghentikan suara sekaligus mencatat sesi tidur.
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
    // setelah layar alarm tampil, sampai "Slide to Unlock" diselesaikan.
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
                      SizedBox(
                        width: double.infinity,
                        child: _SlideToUnlock(
                          enabled: !_dismissing,
                          onUnlocked: _dismissAlarm,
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

/// Geseran "Slide to Unlock" berbentuk kapsul gelap dengan tombol lingkaran
/// terang di sisi kiri. Alarm baru berhenti bila tombol digeser melewati
/// ambang 85% lintasan; bila dilepas lebih awal, tombol kembali ke kiri.
class _SlideToUnlock extends StatefulWidget {
  const _SlideToUnlock({
    required this.enabled,
    required this.onUnlocked,
  });

  final bool enabled;
  final VoidCallback onUnlocked;

  @override
  State<_SlideToUnlock> createState() => _SlideToUnlockState();
}

class _SlideToUnlockState extends State<_SlideToUnlock> {
  static const double _trackHeight = 74;
  static const double _thumbSize = 64;
  static const double _trackPadding = 5;
  static const double _unlockThreshold = 0.85;
  static const Duration _returnDuration = Duration(milliseconds: 240);

  double _offset = 0;
  double _maxOffset = 0;
  bool _dragging = false;

  void _handleDragStart(DragStartDetails _) {
    if (!widget.enabled) return;
    setState(() => _dragging = true);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!widget.enabled || _maxOffset <= 0) return;
    setState(() {
      _offset = (_offset + details.delta.dx).clamp(0.0, _maxOffset);
    });
  }

  void _handleDragEnd(DragEndDetails _) {
    if (!widget.enabled) return;
    final unlocked =
        _maxOffset > 0 && _offset >= _maxOffset * _unlockThreshold;
    if (unlocked) {
      setState(() {
        _dragging = false;
        _offset = _maxOffset;
      });
      widget.onUnlocked();
      return;
    }
    _returnToStart();
  }

  void _handleDragCancel() {
    _returnToStart();
  }

  void _returnToStart() {
    if (!mounted) return;
    setState(() {
      _dragging = false;
      _offset = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxOffset = (constraints.maxWidth -
                _thumbSize -
                _trackPadding * 2)
            .clamp(0.0, double.infinity);
        _maxOffset = maxOffset;
        if (_offset > maxOffset) _offset = maxOffset;
        final progress = maxOffset > 0
            ? (_offset / maxOffset).clamp(0.0, 1.0).toDouble()
            : 0.0;
        final labelOpacity = (1.0 - progress).clamp(0.0, 1.0).toDouble();

        return Semantics(
          button: true,
          label: 'Slide to Unlock',
          child: GestureDetector(
            key: const ValueKey('wake_alarm_slide_track'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart:
                widget.enabled ? _handleDragStart : null,
            onHorizontalDragUpdate:
                widget.enabled ? _handleDragUpdate : null,
            onHorizontalDragEnd: widget.enabled ? _handleDragEnd : null,
            onHorizontalDragCancel:
                widget.enabled ? _handleDragCancel : null,
            child: Container(
              width: double.infinity,
              height: _trackHeight,
              decoration: ShapeDecoration(
                shape: const StadiumBorder(
                  side: BorderSide(color: Color(0xFF262636), width: 2),
                ),
                color: const Color(0xFF0D0D14),
                shadows: [
                  BoxShadow(
                    color: SleeplyColors.accentPurple.withValues(alpha: 0.24),
                    blurRadius: 32,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: _thumbSize + _trackPadding + 6,
                    ),
                    child: Opacity(
                      opacity: labelOpacity,
                      child: Text(
                        'Slide to Unlock',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                          color: Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: _dragging ? Duration.zero : _returnDuration,
                    curve: Curves.easeOutCubic,
                    left: _trackPadding + _offset,
                    top: _trackPadding,
                    width: _thumbSize,
                    height: _thumbSize,
                    child: Container(
                      key: const ValueKey('wake_alarm_slide_thumb'),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF4F1FF),
                        border: Border.all(
                          color: Colors.white,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: SleeplyColors.accentPurple
                                .withValues(alpha: 0.5),
                            blurRadius: 20,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 34,
                        color: Color(0xFF3A2A86),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
