import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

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
    builder: (dialogContext) =>
        _SleepMusicPickerDialog(initialSelectedId: selectedTrackId),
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

    // Tampilkan rekomendasi Jamendo secara otomatis saat modal dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ScheduleProvider>().searchItunesSongs('');
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectAndPlay(ItunesTrack track) async {
    setState(() => _selectedId = track.id);

    final audio = context.read<SleepAudioService>();
    final schedule = context.read<ScheduleProvider>();

    try {
      final resolvedTrack = track.isOffline
          ? track
          : await schedule.ensureTrackMetadata(track);
      if (!mounted) return;

      await audio.playItunesTrack(
        resolvedTrack,
        context: 'preview-sleep',
        loop: false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Musik belum dapat diputar. Coba lagu lain.'),
        ),
      );
    }
  }

  Future<void> _openTrackSource(ItunesTrack track) async {
    if (track.isOffline) return;
    final source = track.trackPageUrl;
    if (source == null || source.isEmpty) return;

    final uri = Uri.tryParse(source);
    if (uri == null || uri.scheme != 'https') return;

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Halaman sumber lagu tidak dapat dibuka.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Halaman sumber lagu tidak dapat dibuka.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final schedule = context.watch<ScheduleProvider>();
    final audio = context.watch<SleepAudioService>();
    final tracks = schedule.displayedMusicTracks;

    return Dialog(
      backgroundColor: SleeplyDecorations.cardSurface(context),
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 650),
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
                      'Musik Lo-fi untuk Tidur',
                      style: Theme.of(context).textTheme.titleLarge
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
                'Pilih instrumental beats dari Jamendo, atau musik tidur '
                'offline bawaan Sleeply saat tidak ada internet. '
                'Ketuk lagu untuk memutar pratinjau.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontSize: 11.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: schedule.searchItunesSongs,
                decoration: InputDecoration(
                  hintText: 'Cari lo-fi, chill, hip-hop, piano beats...',
                  prefixIcon: const Icon(LucideIcons.search, size: 17),
                  suffixIcon: IconButton(
                    tooltip: 'Cari musik',
                    icon: const Icon(LucideIcons.arrowRight, size: 17),
                    onPressed: () =>
                        schedule.searchItunesSongs(_searchCtrl.text),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
              ),
              if (schedule.musicSearchError != null) ...[
                const SizedBox(height: 8),
                Text(
                  schedule.musicSearchError!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: SleeplyColors.primary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: schedule.isSearchingMusic
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: SleeplyColors.primary,
                        ),
                      )
                    : tracks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            'Belum ada lagu yang ditampilkan. Coba kata kunci '
                            'lain atau gunakan musik offline bawaan Sleeply.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: tracks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 9),
                        itemBuilder: (itemContext, index) {
                          final track = tracks[index];
                          final isSelected = track.id == _selectedId;
                          final isPlaying = audio.isPlaying(
                            track.id,
                            'preview-sleep',
                          );
                          final isLoading =
                              audio.isLoading('preview-sleep') && isSelected;

                          return Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? SleeplyColors.accentYellow.withValues(
                                      alpha: 0.28,
                                    )
                                  : SleeplyDecorations.cardSurface(itemContext),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: SleeplyDecorations.borderColor(
                                  itemContext,
                                ).withValues(alpha: isSelected ? 1 : 0.25),
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              children: [
                                InkWell(
                                  onTap: () => _selectAndPlay(track),
                                  borderRadius: BorderRadius.circular(12),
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
                                              style: Theme.of(itemContext)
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
                                              style: Theme.of(itemContext)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(fontSize: 11.5),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${track.durationLabel}  ·  ${track.genreLabel}'
                                              '${track.isOffline ? '  ·  Offline' : ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(itemContext)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(fontSize: 10),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isLoading)
                                        const SizedBox(
                                          width: 19,
                                          height: 19,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: SleeplyColors.primary,
                                          ),
                                        )
                                      else if (isPlaying)
                                        const Icon(
                                          Icons.volume_up,
                                          size: 19,
                                          color: SleeplyColors.primary,
                                        )
                                      else
                                        const Icon(
                                          Icons.play_arrow,
                                          size: 19,
                                          color: SleeplyColors.ink,
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: track.isOffline
                                      ? Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 3,
                                          ),
                                          child: Text(
                                            'Musik offline bawaan Sleeply · Diputar lokal tanpa internet',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(itemContext)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(fontSize: 9.5),
                                          ),
                                        )
                                      : InkWell(
                                          onTap: () => _openTrackSource(track),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 3,
                                            ),
                                            child: Text(
                                              'Music by ${track.artist} · Jamendo · ${track.licenseName ?? 'Creative Commons'}  |  Lihat sumber',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(itemContext)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    fontSize: 9.5,
                                                    decoration:
                                                        TextDecoration.underline,
                                                  ),
                                            ),
                                          ),
                                        ),
                                ),
                              ],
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
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: SleeplyDecorations.borderColor(context),
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: track.artworkUrl100 != null
          ? Image.network(
              track.artworkUrl100!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(LucideIcons.music, color: Colors.white, size: 18),
            )
          : const Icon(LucideIcons.music, color: Colors.white, size: 18),
    );
  }
}
