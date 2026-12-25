import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/album.dart';
import 'glassmorphic_card.dart';
import 'song_artwork.dart';

/// Modern album sleeve card with unified [SongArtwork], count pill, and
/// optional quick-play action button.
class AlbumCard extends StatelessWidget {
  final Album album;
  final int? mediaStoreId;
  final VoidCallback? onTap;
  final VoidCallback? onQuickPlay;

  const AlbumCard({
    super.key,
    required this.album,
    this.mediaStoreId,
    this.onTap,
    this.onQuickPlay,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);

    return GestureDetector(
      onTap: onTap,
      child: GlassmorphicCard(
        borderRadius: 20,
        enableBlur: false,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SongArtwork(
                    artPath: album.artPath,
                    mediaStoreId: mediaStoreId,
                    borderRadius: 14,
                    fallbackIcon: FontAwesomeIcons.compactDisc,
                    accentColor: colors.accent,
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${album.songCount}',
                        style: AppTextStyles.numeric(fontSize: 10.5, color: Colors.white),
                      ),
                    ),
                  ),
                  if (onQuickPlay != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Material(
                        color: colors.accent,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onQuickPlay,
                          child: const Padding(
                            padding: EdgeInsets.all(9),
                            child: FaIcon(FontAwesomeIcons.play, size: 10, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              album.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              album.artist ?? l10n.unknownArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
