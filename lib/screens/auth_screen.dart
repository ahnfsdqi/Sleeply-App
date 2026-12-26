import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/sleep_validators.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_mascot.dart';
import '../widgets/sleeply_toast.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.onAuthSuccess,
  });

  final VoidCallback onAuthSuccess;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  bool _obscurePassword = true;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController(text: 'mahasiswa@unida.gontor.ac.id');
  final _passCtrl = TextEditingController(text: 'sleeply2026');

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
    final settings = context.read<SettingsProvider>().settings;
    await Future.wait([
      context.read<ScheduleProvider>().loadSchedules(uid, settings),
      context.read<HistoryProvider>().loadInitial(uid),
      context.read<ReportProvider>().loadReportData(uid),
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
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: SleeplyColors.accentYellow,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: SleeplyColors.ink,
                                width: 1.5,
                              ),
                            ),
                            child: const Center(
                              child: SleeplyMascot(size: 48, eyesOnly: true),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isRegister
                              ? 'Daftar Akun Sleeply'
                              : 'Masuk ke Sleeply',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontSize: 22),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isRegister
                              ? 'Buat akun baru untuk menyinkronkan jadwal tidur & preferensi iTunes Music.'
                              : 'Sinkronkan jadwal tidur & preferensi iTunes Music di cloud.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 18),
                        if (_isRegister) ...[
                          Text(
                            'Nama Lengkap',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              hintText: 'Contoh: Galih Muhammad',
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
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            hintText: 'mahasiswa@unida.gontor.ac.id',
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
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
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
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                'ATAU',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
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
                          onPressed: auth.isLoading ? null : _handleGoogleSignIn,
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
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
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

class _GoogleAccountTile extends StatelessWidget {
  const _GoogleAccountTile({
    required this.initial,
    required this.badgeColor,
    required this.name,
    required this.email,
    required this.onTap,
  });

  final String initial;
  final Color badgeColor;
  final String name;
  final String email;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SleeplyDecorations.cardSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: SleeplyDecorations.borderColor(context),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
                border: Border.all(color: SleeplyColors.ink, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: const TextStyle(
                  color: SleeplyColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontSize: 14),
                  ),
                  Text(
                    email,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight, size: 18),
          ],
        ),
      ),
    );
  }
}
