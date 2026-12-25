import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_empty_state.dart';

class ArtistsTab extends ConsumerWidget {
  final String filterQuery;
  const ArtistsTab({super.key, this.filterQuery = ''});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final asyncArtists = ref.watch(artistsProvider);
    final hasSong = ref.watch(playerProvider.select((s) => s.currentSong != null));

    return asyncArtists.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e', style: AppTextStyles.bodyMedium())),
      data: (artists) {
        final q = filterQuery;
        final filtered = q.isEmpty
            ? artists
            : artists.where((a) => a.name.toLowerCase().contains(q)).toList();

        if (filtered.isEmpty) {
          return ReimixEmptyState(icon: FontAwesomeIcons.user, title: l10n.noMusicFound);
        }

        return ListView.builder(
          padding: EdgeInsets.only(top: 6, bottom: hasSong ? 186 : 112),
          itemCount: filtered.length,
          itemBuilder: (context, i) {
            final artist = filtered[i];
            return Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.screenPaddingH,
                vertical: 5,
              ),
              child: GlassmorphicCard(
                borderRadius: 16,
                enableBlur: false,
                child: ListTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [colors.accent, colors.secondaryAccent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        artist.name.isNotEmpty ? artist.name[0].toUpperCase() : '?',
                        style: AppTextStyles.titleMedium(color: Colors.white).copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  title: Text(
                    artist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    l10n.songsCount(artist.songCount),
                    style: AppTextStyles.labelSmall(color: colors.textSecondary),
                  ),
                  trailing: FaIcon(
                    FontAwesomeIcons.chevronRight,
                    size: 13,
                    color: colors.textSecondary,
                  ),
                  onTap: () {
                    final encoded = Uri.encodeQueryComponent(artist.name);
                    context.push('/library/detail/artist?name=$encoded');
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
