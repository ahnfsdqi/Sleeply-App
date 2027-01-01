import 'package:flutter/material.dart';

import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';

/// Wheel Picker dua kolom (Jam 04-08 & Menit 00-59) dengan penguncian maks 08:00 (BB-04).
class WheelDurationPicker extends StatefulWidget {
  const WheelDurationPicker({
    super.key,
    required this.initialHours,
    required this.initialMinutes,
    required this.onChanged,
  });

  final int initialHours;
  final int initialMinutes;
  final void Function(int hours, int minutes) onChanged;

  @override
  State<WheelDurationPicker> createState() => _WheelDurationPickerState();
}

class _WheelDurationPickerState extends State<WheelDurationPicker> {
  static const List<int> _hoursValues = [4, 5, 6, 7, 8];
  static const int _minutesCount = 60;

  late int _hours;
  late int _minutes;
  late FixedExtentScrollController _hourCtrl;
  late FixedExtentScrollController _minCtrl;

  @override
  void initState() {
    super.initState();
    _hours = widget.initialHours.clamp(4, 8);
    _minutes = _hours == 8 ? 0 : widget.initialMinutes.clamp(0, 59);
    _hourCtrl = FixedExtentScrollController(
      initialItem: _hoursValues.indexOf(_hours),
    );
    _minCtrl = FixedExtentScrollController(initialItem: _minutes);
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  void _onHourSelected(int index) {
    final nextHour = _hoursValues[index];
    setState(() {
      _hours = nextHour;
      if (_hours == 8 && _minutes != 0) {
        _minutes = 0;
        _minCtrl.animateToItem(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
    widget.onChanged(_hours, _minutes);
  }

  void _onMinuteSelected(int index) {
    if (_hours == 8 && index > 0) {
      setState(() => _minutes = 0);
      _minCtrl.animateToItem(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
      widget.onChanged(8, 0);
      return;
    }
    setState(() => _minutes = index);
    widget.onChanged(_hours, _minutes);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxBg = isDark ? const Color(0xFF14161F) : const Color(0xFFF3F4F6);
    final bandBg = isDark ? SleeplyColors.nightCardAlt : SleeplyColors.surface;
    final ink = SleeplyDecorations.inkColor(context);

    return Container(
      height: 192,
      decoration: BoxDecoration(
        color: boxBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: SleeplyDecorations.borderColor(context)
              .withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(height: 64, width: double.infinity, color: bandBg),
          const Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 24,
            child: CustomPaint(painter: _RulerPainter(isLeft: true)),
          ),
          const Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 24,
            child: CustomPaint(painter: _RulerPainter(isLeft: false)),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              CircleAvatar(radius: 3, backgroundColor: Color(0xFF94A3B8)),
              SizedBox(height: 10),
              CircleAvatar(radius: 3, backgroundColor: Color(0xFF94A3B8)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Row(
              children: [
                Expanded(
                  child: ListWheelScrollView.useDelegate(
                    controller: _hourCtrl,
                    itemExtent: 64,
                    perspective: 0.002,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: _onHourSelected,
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: _hoursValues.length,
                      builder: (context, idx) {
                        final val = _hoursValues[idx];
                        final active = val == _hours;
                        return Center(
                          child: Text(
                            val.toString().padLeft(2, '0'),
                            style: TextStyle(
                              fontSize: active ? 36 : 30,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: active ? ink : ink.withValues(alpha: 0.22),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: ListWheelScrollView.useDelegate(
                    controller: _minCtrl,
                    itemExtent: 64,
                    perspective: 0.002,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: _onMinuteSelected,
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: _minutesCount,
                      builder: (context, idx) {
                        final active = idx == _minutes;
                        return Center(
                          child: Text(
                            idx.toString().padLeft(2, '0'),
                            style: TextStyle(
                              fontSize: active ? 36 : 30,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: active ? ink : ink.withValues(alpha: 0.22),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Wheel picker kustom 1-60 menit untuk jeda pengingat sebelum Sleep Lock.
class WheelMinutesPicker extends StatefulWidget {
  const WheelMinutesPicker({
    super.key,
    required this.initialMinutes,
    required this.onChanged,
  });

  final int initialMinutes;
  final ValueChanged<int> onChanged;

  @override
  State<WheelMinutesPicker> createState() => _WheelMinutesPickerState();
}

class _WheelMinutesPickerState extends State<WheelMinutesPicker> {
  late int _value;
  late FixedExtentScrollController _ctrl;

  @override
  void initState() {
    super.initState();
    _value = widget.initialMinutes.clamp(1, 60);
    _ctrl = FixedExtentScrollController(initialItem: _value - 1);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxBg = isDark ? const Color(0xFF14161F) : const Color(0xFFF3F4F6);
    final bandBg = isDark ? SleeplyColors.nightCardAlt : SleeplyColors.surface;
    final ink = SleeplyDecorations.inkColor(context);

    return Container(
      height: 192,
      decoration: BoxDecoration(
        color: boxBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: SleeplyDecorations.borderColor(context)
              .withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(height: 64, width: double.infinity, color: bandBg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: ListWheelScrollView.useDelegate(
                    controller: _ctrl,
                    itemExtent: 64,
                    perspective: 0.002,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: (idx) {
                      setState(() => _value = idx + 1);
                      widget.onChanged(_value);
                    },
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: 60,
                      builder: (context, idx) {
                        final val = idx + 1;
                        final active = val == _value;
                        return Center(
                          child: Text(
                            '$val',
                            style: TextStyle(
                              fontSize: active ? 36 : 30,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: active ? ink : ink.withValues(alpha: 0.22),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      'Menit',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  const _RulerPainter({required this.isLeft});

  final bool isLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final tickPaint = Paint()
      ..color = const Color(0xFF94A3B8).withValues(alpha: 0.45)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    for (double y = 24; y <= 168; y += 8) {
      if ((y - 96).abs() < 1) continue;
      final isMajor = y == 32 || y == 160;
      final len = isMajor ? 18.0 : 7.0;
      final x1 = isLeft ? 0.0 : size.width - len;
      final x2 = isLeft ? len : size.width;
      canvas.drawLine(Offset(x1, y), Offset(x2, y), tickPaint);
    }

    final centerPaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(isLeft ? 0 : 3, 96),
      Offset(isLeft ? 21 : size.width, 96),
      centerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RulerPainter oldDelegate) =>
      oldDelegate.isLeft != isLeft;
}
