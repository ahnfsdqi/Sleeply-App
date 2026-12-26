import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../services/audio_service.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/modals/math_unlock_modal.dart';
import '../widgets/sleeply_toast.dart';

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

class _SleepLockScreenState extends State<SleepLockScreen> {
  static const List<List<Color>> _wallpapers = [
    [Color(0xFF312E81), Color(0xFF1E1B4B), Color(0xFF090A0F)],
    [Color(0xFF0F766E), Color(0xFF134E4A), Color(0xFF070B0E)],
    [Color(0xFF581C87), Color(0xFF2E1065), Color(0xFF09070F)],
    [Color(0xFF9A3412), Color(0xFF431407), Color(0xFF09080A)],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final schedProv = context.read<ScheduleProvider>();
      final settings = context.read<SettingsProvider>().settings;
      final track = schedProv.getActiveSleepTrack(settings);
      context.read<SleepAudioService>().playItunesTrack(
            track,
            context: 'sleep-lock',
            loop: true,
            fadeIn: true,
          );
    });
  }

  Future<void> _cycleOrUploadWallpaper() async {
    final settingsProv = context.read<SettingsProvider>();
    final nextIdx = (settingsProv.settings.lockWallpaperIndex + 1) % 4;
    if (nextIdx == 0 && !kIsWeb) {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        imageQuality: 85,
      );
      if (picked != null) {
        await settingsProv.setCustomLockWallpaper(picked.path);
        if (mounted) showSleeplyToast(context, 'Wallpaper kustom diterapkan');
        return;
      }
    }
    await settingsProv.cycleLockWallpaper();
    if (mounted) showSleeplyToast(context, 'Wallpaper layar kunci diganti');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>().settings;
    final schedProv = context.watch<ScheduleProvider>();
    final sessionProv = context.watch<SleepSessionProvider>();
    final audio = context.watch<SleepAudioService>();

    final track = schedProv.getActiveSleepTrack(settings);
    final waketime = sessionProv.activeSession?.waketime ??
        schedProv.activeSchedule?.waketime ??
        '05:30';
    final now = DateTime.now();
    final clockStr = DateFormatters.formatHHMM(now);
    final dateStr = DateFormatters.formatFullIndonesianDate(now);
    final customPath = settings.customLockWallpaperPath;
    final colors = _wallpapers[settings.lockWallpaperIndex % _wallpapers.length];

    return Scaffold(
      backgroundColor: const Color(0xFF07080D),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (customPath != null && customPath.isNotEmpty && !kIsWeb)
            Image.file(File(customPath), fit: BoxFit.cover)
          else
            Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.5),
                  radius: 1.2,
                  colors: colors,
                ),
              ),
            ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Container(color: Colors.black.withValues(alpha: 0.72)),
          ),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'SLEEPLY LOCK',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                          InkWell(
                            onTap: _cycleOrUploadWallpaper,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(
                                    LucideIcons.image,
                                    size: 13,
                                    color: Colors.white70,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Ganti Wallpaper',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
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
                      Column(
                        children: [
                          const Text(
                            'Sleep Well',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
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
                          const SizedBox(height: 16),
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
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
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
                                              .withValues(alpha: 0.55),
                                        ),
                                      ),
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        audio.isOfflineFallback
                                            ? '${track.title} - Mode Offline (Relaksasi Lokal)'
                                            : '${track.artist} - iTunes Music (Loop)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.white
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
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
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.09),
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
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: widget.onWakeTimeArrived,
                            child: Text(
                              'Simulasi Jam Bangun Tiba ->',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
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
        ],
      ),
    );
  }
}
