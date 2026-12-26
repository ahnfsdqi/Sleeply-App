import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/itunes_track.dart';
import '../../providers/schedule_provider.dart';
import '../../services/audio_service.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../sleeply_button.dart';
import '../sleeply_card.dart';

Future<String?> showSleepMusicPickerModal(
  BuildContext context, {
  required String selectedTrackId,
}) async {
  final audioService = context.read<SleepAudioService>();
  final scheduleProvider = context.read<ScheduleProvider>();
  scheduleProvider.clearMusicSearch();

  final picked = await showDialog<String>(
    context: context,
    builder: (ctx) => _SleepMusicPickerDialog(initialSelectedId: selectedTrackId),
  );

  await audioService.stopAll();
  return picked;
}

class _SleepMusicPickerDialog extends StatefulWidget {
  const _SleepMusicPickerDialog({required this.initialSelectedId});

  final String initialSelectedId;

  @override
  State<_SleepMusicPickerDialog> createState() =>
      _SleepMusicPickerDialogState();
}

class _SleepMusicPickerDialogState extends State<_SleepMusicPickerDialog> {
  late String _selectedId;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialSelectedId;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectAndPlay(ItunesTrack track) async {
    setState(() => _selectedId = track.id);
    final audio = context.read<SleepAudioService>();
    final sched = context.read<ScheduleProvider>();
    await sched.ensureTrackMetadata(track);
    await audio.playItunesTrack(track, context: 'preview-sleep');
  }

  @override
  Widget build(BuildContext context) {
    final sched = context.watch<ScheduleProvider>();
    final audio = context.watch<SleepAudioService>();
    final tracks = sched.displayedMusicTracks;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 580),
        child: SleeplyCard(
          roundedUniform: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: SleeplyColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: SleeplyDecorations.borderColor(context),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.music,
                      size: 16,
                      color: SleeplyColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pilih Musik Tidur',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontSize: 17),
                    ),
                  ),
                  SleeplyIconCircleButton(
                    icon: LucideIcons.x,
                    semanticLabel: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(_selectedId),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Ketuk lagu di bawah untuk memilih dan memutar pratinjau audio dari iTunes Search API.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 11.5),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (val) => sched.searchItunesSongs(val),
                decoration: InputDecoration(
                  hintText: 'Cari lagu atau artis di iTunes...',
                  prefixIcon: const Icon(LucideIcons.search, size: 17),
                  suffixIcon: IconButton(
                    tooltip: 'Cari',
                    icon: const Icon(LucideIcons.arrowRight, size: 17),
                    onPressed: () => sched.searchItunesSongs(_searchCtrl.text),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
              ),
              if (sched.musicSearchError != null) ...[
                const SizedBox(height: 6),
                Text(
                  sched.musicSearchError!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: SleeplyColors.primary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: sched.isSearchingMusic
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: SleeplyColors.primary,
                        ),
                      )
                    : ListView.separated(
                        itemCount: tracks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (ctx, idx) {
                          final track = tracks[idx];
                          final isSelected = track.id == _selectedId;
                          final isPlaying =
                              audio.isPlaying(track.id, 'preview-sleep');
                          final isLoading =
                              audio.isLoading('preview-sleep') && isSelected;

                          return InkWell(
                            onTap: () => _selectAndPlay(track),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? SleeplyColors.accentYellow
                                        .withValues(alpha: 0.30)
                                    : SleeplyDecorations.cardSurface(ctx),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? SleeplyDecorations.borderColor(ctx)
                                      : SleeplyDecorations.borderColor(ctx)
                                          .withValues(alpha: 0.25),
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  _TrackCover(track: track),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          track.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        Text(
                                          track.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(fontSize: 11.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (isLoading)
                                    const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: SleeplyColors.primary,
                                      ),
                                    )
                                  else if (isPlaying)
                                    const Icon(
                                      LucideIcons.music,
                                      size: 18,
                                      color: SleeplyColors.primary,
                                    )
                                  else if (isSelected)
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: SleeplyColors.accentYellow,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: SleeplyColors.ink,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        LucideIcons.check,
                                        size: 13,
                                        color: SleeplyColors.ink,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              SleeplyPillButton(
                label: 'Selesai Memilih',
                onPressed: () => Navigator.of(context).pop(_selectedId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackCover extends StatelessWidget {
  const _TrackCover({required this.track});

  final ItunesTrack track;

  @override
  Widget build(BuildContext context) {
    final bg = Color(track.coverColorHex);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SleeplyColors.ink, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: track.artworkUrl100 != null
          ? Image.network(
              track.artworkUrl100!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                LucideIcons.music,
                color: Colors.white,
                size: 18,
              ),
            )
          : const Icon(LucideIcons.music, color: Colors.white, size: 18),
    );
  }
}
