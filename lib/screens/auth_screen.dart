import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/notification_log_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../services/device_admin_service.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/sleep_validators.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_toast.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onAuthSuccess});

  final VoidCallback onAuthSuccess;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  bool _obscurePassword = true;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController(
    text: 'user@gmail.com',
  );
  final _passCtrl = TextEditingController();

  String? _nameError;
  String? _emailError;
  String? _passError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUserDataAndProceed() async {
    final auth = context.read<AuthProvider>();
    final uid = auth.user?.uid;

    if (uid == null) return;

    final settingsProv = context.read<SettingsProvider>();
    final settings = settingsProv.settings;
    final scheduleProvider = context.read<ScheduleProvider>();
    final historyProvider = context.read<HistoryProvider>();
    final reportProvider = context.read<ReportProvider>();
    final notificationLogs = context.read<NotificationLogProvider>();
    final sessionProvider = context.read<SleepSessionProvider>();
    final deviceAdmin = context.read<DeviceAdminService>();

    // Pastikan seluruh state memori akun sebelumnya benar-benar bersih
    // sebelum data akun yang baru dimuat.
    historyProvider.reset();
    reportProvider.reset();
    await scheduleProvider.reset(settings: settings);
    notificationLogs.resetMemory();
    await sessionProvider.resetForAccount();

    notificationLogs.loadForUser(uid);
    final pendingReminderLogs =
        await deviceAdmin.consumePendingBedtimeReminderLogs();
    for (final item in pendingReminderLogs) {
      final ts = (item['timestampMs'] as num?)?.toInt() ?? 0;
      await notificationLogs.logBedtimeReminder(
        reminderMinutes: (item['reminderMinutes'] as num?)?.toInt(),
        bedtime: item['bedtime'] as String?,
        message: item['message'] as String?,
        at: ts > 0 ? DateTime.fromMillisecondsSinceEpoch(ts) : null,
      );
    }

    await Future.wait([
      scheduleProvider.loadSchedules(uid, settings),
      historyProvider.loadInitial(uid),
      reportProvider.loadReportData(uid),
    ]);

    if (mounted) widget.onAuthSuccess();
  }

  Future<void> _submitEmailAuth() async {
    setState(() {
      _nameError = _isRegister
          ? SleepValidators.validateName(_nameCtrl.text)
          : null;
      _emailError = SleepValidators.validateEmail(_emailCtrl.text);
      _passError = SleepValidators.validatePassword(_passCtrl.text);
    });

    if (_nameError != null || _emailError != null || _passError != null) {
      return;
    }

    final auth = context.read<AuthProvider>();

    final ok = _isRegister
        ? await auth.registerWithEmail(
            _nameCtrl.text,
            _emailCtrl.text,
            _passCtrl.text,
          )
        : await auth.signInWithEmail(_emailCtrl.text, _passCtrl.text);

    if (!mounted) return;

    if (ok) {
      showSleeplyToast(context, 'Selamat datang, ${auth.user?.name ?? ''}!');

      await _loadUserDataAndProceed();
    } else if (auth.errorMessage != null) {
      showSleeplyToast(context, auth.errorMessage!);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.signInWithGoogle();

    if (!mounted) return;

    if (ok) {
      showSleeplyToast(
        context,
        'Masuk dengan Google sebagai ${auth.user?.name ?? ''}',
      );

      await _loadUserDataAndProceed();
    } else if (auth.errorMessage != null) {
      showSleeplyToast(context, auth.errorMessage!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: SleeplyTexturedBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SleeplyAccentFrame(
                  frameColor: SleeplyColors.accentBlue,
                  child: SleeplyInnerCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 104,
                            height: 104,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: SleeplyColors.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: SleeplyColors.ink,
                                width: 1.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: SleeplyColors.shadowInk,
                                  offset: Offset(3, 3),
                                  blurRadius: 0,
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/images/sleeply_logo.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isRegister
                              ? 'Daftar Akun Sleeply'
                              : 'Masuk ke Sleeply',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontSize: 22),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isRegister
                              ? 'Buat akun baru untuk menyinkronkan jadwal tidur & preferensi Jamendo Music.'
                              : 'Sinkronkan jadwal tidur & preferensi Jamendo Music di cloud.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 18),
                        if (_isRegister) ...[
                          Text(
                            'Nama Lengkap',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Contoh: Username',
                            ),
                          ),
                          if (_nameError != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              _nameError!,
                              style: const TextStyle(
                                color: SleeplyColors.dangerFg,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                        ],
                        Text(
                          'Email',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            hintText: 'user@gmail.com',
                          ),
                        ),
                        if (_emailError != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _emailError!,
                            style: const TextStyle(
                              color: SleeplyColors.dangerFg,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          'Kata Sandi',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _passCtrl,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            hintText: 'Minimal 6 karakter',
                            suffixIcon: IconButton(
                              tooltip: 'Tampilkan atau sembunyikan kata sandi',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        if (_passError != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            _passError!,
                            style: const TextStyle(
                              color: SleeplyColors.dangerFg,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        SleeplyPillButton(
                          label: _isRegister ? 'Daftar Sekarang' : 'Masuk',
                          isLoading: auth.isLoading,
                          onPressed: _submitEmailAuth,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(child: DashedDivider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Text(
                                'ATAU',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            const Expanded(child: DashedDivider()),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SleeplyPillButton(
                          label: 'Lanjutkan dengan Google',
                          icon: LucideIcons.user,
                          backgroundColor: SleeplyColors.primary,
                          foregroundColor: SleeplyColors.ink,
                          onPressed: auth.isLoading
                              ? null
                              : _handleGoogleSignIn,
                        ),
                        const SizedBox(height: 14),
                        const DashedDivider(),
                        const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              _isRegister
                                  ? 'Sudah punya akun?'
                                  : 'Belum punya akun?',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontSize: 12),
                            ),
                            TextButton(
                              onPressed: () => setState(() {
                                _isRegister = !_isRegister;
                                _nameError = null;
                                _emailError = null;
                                _passError = null;
                              }),
                              child: Text(
                                _isRegister
                                    ? 'Masuk di sini'
                                    : 'Daftar Akun Baru',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  decoration: TextDecoration.underline,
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
          ),
        ),
      ),
    );
  }
}
