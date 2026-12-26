import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../../utils/sleep_validators.dart';
import '../sleeply_button.dart';
import '../sleeply_toast.dart';

Future<void> showProfileEditModal(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final user = auth.user;
  final nameCtrl = TextEditingController(text: user?.name ?? '');
  String? tempAvatar = user?.avatar;
  bool removeAvatar = false;
  String? nameError;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final initial = nameCtrl.text.trim().isNotEmpty
            ? nameCtrl.text.trim()[0].toUpperCase()
            : 'M';

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: SleeplyDecorations.cardSurface(ctx),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(
                color: SleeplyDecorations.borderColor(ctx),
                width: 1.5,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Edit Profil',
                        style: Theme.of(ctx)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontSize: 20),
                      ),
                      SleeplyIconCircleButton(
                        icon: LucideIcons.x,
                        semanticLabel: 'Tutup',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: SleeplyColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: SleeplyColors.ink, width: 1.5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: (!removeAvatar &&
                              tempAvatar != null &&
                              tempAvatar!.isNotEmpty)
                          ? (!kIsWeb && !tempAvatar!.startsWith('http')
                              ? Image.file(
                                  File(tempAvatar!),
                                  fit: BoxFit.cover,
                                  width: 92,
                                  height: 92,
                                )
                              : Image.network(
                                  tempAvatar!,
                                  fit: BoxFit.cover,
                                  width: 92,
                                  height: 92,
                                ))
                          : Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                color: SleeplyColors.ink,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SleeplyPillButton(
                        label: 'Pilih Foto',
                        icon: LucideIcons.camera,
                        minHeight: 40,
                        backgroundColor: SleeplyDecorations.cardSurface(ctx),
                        foregroundColor: SleeplyDecorations.inkColor(ctx),
                        onPressed: () async {
                          final picker = ImagePicker();
                          final picked = await picker.pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 480,
                            imageQuality: 82,
                          );
                          if (picked != null) {
                            setModalState(() {
                              tempAvatar = picked.path;
                              removeAvatar = false;
                            });
                          }
                        },
                      ),
                      if (!removeAvatar &&
                          tempAvatar != null &&
                          tempAvatar!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        SleeplyPillButton(
                          label: 'Hapus Foto',
                          icon: LucideIcons.trash2,
                          minHeight: 40,
                          backgroundColor: SleeplyDecorations.cardSurface(ctx),
                          foregroundColor: SleeplyColors.dangerFg,
                          onPressed: () {
                            setModalState(() {
                              tempAvatar = null;
                              removeAvatar = true;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Username / Nama Pengguna',
                    style: Theme.of(ctx)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Masukkan username baru...',
                    ),
                  ),
                  if (nameError != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      nameError!,
                      style: const TextStyle(
                        color: SleeplyColors.dangerFg,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Email Akun',
                    style: Theme.of(ctx)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    readOnly: true,
                    controller: TextEditingController(text: user?.email ?? ''),
                    decoration: InputDecoration(
                      fillColor: SleeplyDecorations.softCreamSurface(ctx),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: SleeplyPillButton(
                          label: 'Batal',
                          backgroundColor: SleeplyDecorations.cardSurface(ctx),
                          foregroundColor: SleeplyDecorations.inkColor(ctx),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SleeplyPillButton(
                          label: 'Simpan Profil',
                          onPressed: () async {
                            final err = SleepValidators.validateName(
                              nameCtrl.text,
                              fieldLabel: 'Username',
                            );
                            if (err != null) {
                              setModalState(() => nameError = err);
                              return;
                            }
                            await auth.updateProfile(
                              name: nameCtrl.text,
                              avatar: tempAvatar,
                              clearAvatar: removeAvatar,
                            );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                              showSleeplyToast(
                                context,
                                'Profil & foto berhasil diperbarui!',
                              );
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
        );
      },
    ),
  );
  nameCtrl.dispose();
}
