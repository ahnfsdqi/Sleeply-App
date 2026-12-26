import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';

class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  static const List<(IconData, String)> _items = [
    (LucideIcons.home, 'Dashboard'),
    (LucideIcons.layoutGrid, 'Jadwal Tidur'),
    (LucideIcons.history, 'Riwayat Tidur'),
    (LucideIcons.barChart3, 'Laporan Tidur'),
    (LucideIcons.user, 'Pengaturan'),
  ];

  @override
  Widget build(BuildContext context) {
    final border = SleeplyDecorations.borderColor(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: SleeplyColors.primary,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                offset: const Offset(0, 8),
                blurRadius: 20,
              ),
            ],
          ),
          child: Row(
            children: List.generate(_items.length, (idx) {
              final (icon, label) = _items[idx];
              final isSelected = idx == currentIndex;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  label: label,
                  child: Tooltip(
                    message: label,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => onSelect(idx),
                        borderRadius: BorderRadius.circular(999),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 44,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? SleeplyColors.accentYellow
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                            border: isSelected
                                ? Border.all(color: SleeplyColors.ink, width: 1.5)
                                : Border.all(color: Colors.transparent, width: 1.5),
                          ),
                          child: Icon(
                            icon,
                            size: 20,
                            color: isSelected
                                ? SleeplyColors.ink
                                : SleeplyColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
