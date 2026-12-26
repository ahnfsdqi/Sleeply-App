import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _slideIndex = 0;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      badge: 'Langkah 1 dari 3 - Penjadwalan & iTunes Music',
      badgeBg: Color(0xFFF3E8FF),
      badgeFg: SleeplyColors.purplePillFg,
      visualBg: SleeplyColors.accentPurple,
      icon: LucideIcons.moonStar,
      iconColor: Colors.white,
      title: 'Tidur Teratur & iTunes Music',
      desc:
          'Atur jadwal tidur harian dan pilih musik pengantar tidur maupun bangun tidur dari katalog iTunes Search API lengkap dengan pratinjau audio langsung.',
    ),
    _OnboardingSlide(
      badge: 'Langkah 2 dari 3 - Keamanan Android',
      badgeBg: Color(0xFFFFF3C4),
      badgeFg: SleeplyColors.ink,
      visualBg: SleeplyColors.accentYellow,
      icon: LucideIcons.shieldCheck,
      iconColor: SleeplyColors.ink,
      title: 'Edukasi Izin Device Administrator',
      desc:
          'Sleeply mengunci layar perangkat secara otomatis tepat saat waktu tidur tiba menggunakan izin eksplisit Android DevicePolicyManager sambil memutar musik tidur.',
    ),
    _OnboardingSlide(
      badge: 'Langkah 3 dari 3 - Panduan Uninstall',
      badgeBg: Color(0xFFFFEDE6),
      badgeFg: SleeplyColors.ink,
      visualBg: SleeplyColors.primary,
      icon: LucideIcons.info,
      iconColor: SleeplyColors.ink,
      title: 'Nonaktifkan Izin Sebelum Uninstall',
      desc:
          'Jika suatu saat ingin menghapus aplikasi, cukup matikan sakelar "Device Administrator" di menu Pengaturan agar proses uninstall berjalan lancar.',
    ),
  ];

  Future<void> _finish() async {
    await context.read<AuthProvider>().completeOnboarding();
    if (mounted) widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_slideIndex];
    final isLast = _slideIndex == _slides.length - 1;

    return Scaffold(
      body: SleeplyTexturedBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SleeplyCard(
                      roundedUniform: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: SleeplyColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: SleeplyColors.ink,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.moon,
                                  size: 16,
                                  color: SleeplyColors.ink,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Sleeply',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontSize: 18),
                              ),
                            ],
                          ),
                          SleeplyPillButton(
                            label: 'Lewati',
                            minHeight: 40,
                            backgroundColor:
                                SleeplyDecorations.softCreamSurface(context),
                            foregroundColor:
                                SleeplyDecorations.inkColor(context),
                            onPressed: _finish,
                          ),
                        ],
                      ),
                    ),
                    SleeplyAccentFrame(
                      frameColor: SleeplyColors.accentBlue,
                      child: SleeplyInnerCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                color: slide.visualBg,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: SleeplyColors.ink,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                slide.icon,
                                size: 42,
                                color: slide.iconColor,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: slide.badgeBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: SleeplyColors.ink.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                slide.badge,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: slide.badgeFg,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(fontSize: 22),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.desc,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 13.5, height: 1.5),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(_slides.length, (idx) {
                                final active = idx == _slideIndex;
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _slideIndex = idx),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    width: active ? 32 : 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? SleeplyColors.primary
                                          : SleeplyColors.hairline,
                                      borderRadius: BorderRadius.circular(999),
                                      border: active
                                          ? Border.all(
                                              color: SleeplyColors.ink,
                                              width: 1,
                                            )
                                          : null,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        if (_slideIndex > 0) ...[
                          SleeplyPillButton(
                            label: 'Kembali',
                            backgroundColor:
                                SleeplyDecorations.cardSurface(context),
                            foregroundColor:
                                SleeplyDecorations.inkColor(context),
                            onPressed: () =>
                                setState(() => _slideIndex--),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: SleeplyPillButton(
                            label: isLast ? 'Masuk ke Dashboard' : 'Lanjut',
                            trailingIcon: LucideIcons.arrowRight,
                            onPressed: () {
                              if (isLast) {
                                _finish();
                              } else {
                                setState(() => _slideIndex++);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.badge,
    required this.badgeBg,
    required this.badgeFg,
    required this.visualBg,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.desc,
  });

  final String badge;
  final Color badgeBg;
  final Color badgeFg;
  final Color visualBg;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String desc;
}
