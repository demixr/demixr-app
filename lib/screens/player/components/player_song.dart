import 'package:demixr_app/components/extended_widgets.dart';
import 'package:demixr_app/components/song_widget.dart';
import 'package:demixr_app/constants.dart';
import 'package:demixr_app/providers/library_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class PlayerSong extends StatelessWidget {
  final bool compact;
  final bool inline;

  const PlayerSong({super.key, this.compact = false, this.inline = false});

  @override
  Widget build(BuildContext context) {
    final currentSong = context.watch<LibraryProvider>().currentSong;
    return currentSong.fold((_) => const SizedBox.shrink(), (song) {
      final cover = AlbumCover(
        imagePath: song.albumCover,
        size: inline ? 80 : (compact ? 180 : 280),
      );
      final info = SongInfos(
        title: song.title,
        artists: song.artists,
        alignCenter: !inline,
        size: compact ? 18 : 22,
      );
      final model = DecoratedBox(
        decoration: BoxDecoration(
          color: ColorPalette.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            song.modelName,
            style: const TextStyle(
              color: ColorPalette.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );

      if (inline) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: ColorPalette.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ColorPalette.outline),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                cover,
                const SizedBox(width: 14),
                Expanded(
                  child: SpacedColumn(
                    spacing: 8,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [info, model],
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return Center(
        child: SpacedColumn(
          spacing: compact ? 16 : 24,
          mainAxisSize: MainAxisSize.min,
          children: [cover, info, model],
        ),
      );
    });
  }
}
