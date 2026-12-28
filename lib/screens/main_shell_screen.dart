import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../services/notification_service.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_mascot.dart';
import '../widgets/sleeply_toast.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'report_screen.dart';
import 'schedule_list_screen.dart';
import 'settings_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    required this.onOpenSleepLock,
    required this.onReplayOnboarding,
    required this.onLoggedOut,
  });

  final VoidCallback onOpenSleepLock;
  final VoidCallback onReplayOnboarding;
  final VoidCallback onLoggedOut;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentTab = 0;

  void _switchTab(int index) {
    setState(() => _currentTab = index);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final settings = context.watch<SettingsProvider>().settings;

    return Scaffold(
      extendBody: true,
      body: SleeplyTexturedBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: SleeplyCard(
                      roundedUniform: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _switchTab(4),
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: SleeplyColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: SleeplyColors.ink,
                                  width: 1.5,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: _buildAvatarContent(user?.avatar),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Halo, ${user?.firstName ?? 'Mahasiswa'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                Text(
                                  'Welcome Back',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              InkWell(
                                onTap: () async {
                                  if (!settings.notifications) {
                                    showSleeplyToast(
                                      context,
                                      'Notifikasi pengingat sedang dimatikan di Pengaturan',
                                    );
                                    return;
                                  }

                                  final sent = await context
                                      .read<NotificationService>()
                                      .showBedtimeReminderNow(
                                        settings.reminderMinutes,
                                      );
                                  if (!context.mounted) return;

                                  showSleeplyToast(
                                    context,
                                    sent
                                        ? 'Notifikasi sistem Sleeply berhasil dikirim'
                                        : 'Izin notifikasi belum aktif. Periksa Pengaturan Android.',
                                  );
                                },
                                customBorder: const CircleBorder(),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: SleeplyDecorations.softCreamSurface(
                                      context,
                                    ),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: SleeplyDecorations.borderColor(
                                        context,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    LucideIcons.bell,
                                    size: 18,
                                    color: SleeplyDecorations.inkColor(context),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: settings.notifications
                                        ? SleeplyColors.accentBlue
                                        : SleeplyColors.hairline,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: SleeplyColors.ink,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _currentTab,
                      children: [
                        DashboardScreen(
                          onNavigateTab: _switchTab,
                          onOpenSleepLock: widget.onOpenSleepLock,
                        ),
                        const ScheduleListScreen(),
                        const HistoryScreen(),
                        const ReportScreen(),
                        SettingsScreen(
                          onReplayOnboarding: widget.onReplayOnboarding,
                          onLoggedOut: widget.onLoggedOut,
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
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: FloatingPillNav(
            currentIndex: _currentTab,
            onSelect: _switchTab,
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarContent(String? avatarPath) {
    if (avatarPath == null || avatarPath.isEmpty) {
      return const Center(child: SleeplyMascot(size: 32, eyesOnly: true));
    }
    if (!kIsWeb && !avatarPath.startsWith('http')) {
      return Image.file(
        File(avatarPath),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Center(child: SleeplyMascot(size: 32, eyesOnly: true)),
      );
    }
    return Image.network(
      avatarPath,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          const Center(child: SleeplyMascot(size: 32, eyesOnly: true)),
    );
  }
}
