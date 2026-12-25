import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../domain/entities/playlist.dart';
import '../../../domain/entities/song.dart';
import '../../providers/di_providers.dart';
import '../../providers/library_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_bottom_sheet.dart';
import '../../widgets/reimix_dialog.dart';
import '../../widgets/reimix_empty_state.dart';
import '../../widgets/reimix_section_header.dart';
import '../../widgets/reimix_snackbar.dart';
import '../../widgets/song_artwork.dart';

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final mood = ref.watch(moodProvider);
    final moodColors = MoodTheme.of(mood);
    final playlistsAsync = ref.watch(playlistProvider);
    final hasSong = ref.watch(playerProvider.select((s) => s.currentSong != null));

    final moodMixCount = ref.watch(moodSongsProvider(mood)).value?.length ?? 0;
    final favCount = ref.watch(allFavoritesProvider).value?.length ?? 0;
    final mostCount = ref.watch(mostPlayedProvider).value?.length ?? 0;
    final recentCount = ref.watch(recentlyPlayedProvider).value?.length ?? 0;
    final weekCount = ref.watch(addedThisWeekProvider).value?.length ?? 0;
    final neverCount = ref.watch(neverPlayedProvider).value?.length ?? 0;

    final smartMixes = [
      (
        label: l10n.moodMixTitle(mood),
        count: moodMixCount,
        icon: FontAwesomeIcons.wandMagicSparkles,
        colors: moodColors.gradientColors,
        route: '/playlists/smart/mood_${mood.name}',
      ),
      (
        label: l10n.yourFavorites,
        count: favCount,
        icon: FontAwesomeIcons.solidHeart,
        colors: const [Color(0xFFFF416C), Color(0xFFFF4B2B)],
        route: '/playlists/smart/favorites',
      ),
      (
        label: l10n.mostPlayed,
        count: mostCount,
        icon: FontAwesomeIcons.chartLine,
        colors: const [Color(0xFF7F00FF), Color(0xFFE100FF)],
        route: '/playlists/smart/most_played',
      ),
      (
        label: l10n.recentlyPlayed,
        count: recentCount,
        icon: FontAwesomeIcons.clockRotateLeft,
        colors: const [Color(0xFF00B4DB), Color(0xFF0083B0)],
        route: '/playlists/smart/recently_played',
      ),
      (
        label: l10n.addedThisWeek,
        count: weekCount,
        icon: FontAwesomeIcons.calendarWeek,
        colors: const [Color(0xFF11998E), Color(0xFF38EF7D)],
        route: '/playlists/smart/added_this_week',
      ),
      (
        label: l10n.neverPlayed,
        count: neverCount,
        icon: FontAwesomeIcons.compass,
        colors: const [Color(0xFFF2994A), Color(0xFFF2C94C)],
        route: '/playlists/smart/never_played',
      ),
    ];

    final isWide = MediaQuery.sizeOf(context).width > 640;

    return Scaffold(
      body: AmbientMoodBackground(
        mood: mood,
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Header
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp16,
                  AppDimensions.screenPaddingH,
                  AppDimensions.sp4,
                ),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.playlists,
                          style: AppTextStyles.headlineLarge(color: colors.textPrimary),
                        ),
                      ),
                      GlassmorphicCard(
                        borderRadius: 14,
                        enableBlur: false,
                        child: IconButton(
                          tooltip: l10n.importM3u,
                          icon: FaIcon(FontAwesomeIcons.fileImport, size: 15, color: colors.accent),
                          onPressed: () => _showImportM3uDialog(context, ref),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Editorial Smart Mixes Carousel
              SliverToBoxAdapter(child: ReimixSectionHeader(title: l10n.smartMixes)),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 122,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
                    itemCount: smartMixes.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final mix = smartMixes[i];
                      return GestureDetector(
                        onTap: () => context.go(mix.route),
                        child: Container(
                          width: 148,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: mix.colors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: mix.colors.first.withValues(alpha: 0.30),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.22),
                                      shape: BoxShape.circle,
                                    ),
                                    child: FaIcon(mix.icon, color: Colors.white, size: 14),
                                  ),
                                  Text(
                                    '${mix.count}',
                                    style: AppTextStyles.numeric(
                                      fontSize: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                mix.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.titleMedium(color: Colors.white).copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // User Playlists Bento Grid
              SliverToBoxAdapter(
                child: ReimixSectionHeader(
                  title: l10n.myPlaylists,
                  actionLabel: l10n.newPlaylist,
                  onAction: () => _showCreateDialog(context, ref),
                ),
              ),
              playlistsAsync.when(
                loading: () => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('$e'))),
                data: (playlists) {
                  final userPlaylists = playlists.where((p) => !p.isSmartPlaylist).toList();
                  if (userPlaylists.isEmpty) {
                    return SliverToBoxAdapter(
                      child: ReimixEmptyState(
                        icon: FontAwesomeIcons.listUl,
                        title: l10n.noPlaylistsYet,
                        actionLabel: l10n.createPlaylist,
                        actionIcon: FontAwesomeIcons.plus,
                        onAction: () => _showCreateDialog(context, ref),
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isWide ? 4 : 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.80,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final pl = userPlaylists[i];
                          return _UserPlaylistCard(
                            playlist: pl,
                            onTap: () => context.go('/playlists/detail/${pl.id}'),
                            onMenuTap: () => _showContextMenu(context, ref, pl),
                            onQuickPlay: pl.songs.isEmpty
                                ? null
                                : () => ref.read(playerProvider.notifier).play(
                                    pl.songs.first,
                                    queue: pl.songs,
                                    index: 0,
                                  ),
                          );
                        },
                        childCount: userPlaylists.length,
                      ),
                    ),
                  );
                },
              ),

              SliverToBoxAdapter(child: SizedBox(height: hasSong ? 186 : 112)),
            ],
          ),
        ),
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: hasSong ? 172 : 96),
        child: FloatingActionButton(
          tooltip: l10n.newPlaylist,
          backgroundColor: colors.accent,
          foregroundColor: Colors.white,
          onPressed: () => _showCreateDialog(context, ref),
          child: const FaIcon(FontAwesomeIcons.plus),
        ),
      ),
    );
  }

  void _showContextMenu(BuildContext context, WidgetRef ref, Playlist pl) {
    final l10n = context.l10n;
    showReimixBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pl.songs.isNotEmpty)
              ReimixDialogMenuItem(
                icon: FontAwesomeIcons.circlePlay,
                label: l10n.playAll,
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(playerProvider.notifier).play(pl.songs.first, queue: pl.songs, index: 0);
                },
              ),
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.penToSquare,
              label: l10n.rename,
              onTap: () {
                Navigator.pop(ctx);
                _showRenameDialog(context, ref, pl);
              },
            ),
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.image,
              label: l10n.editCover,
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                if (picked != null) {
                  await ref.read(playlistProvider.notifier).updateCover(pl.id, picked.path);
                }
              },
            ),
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.fileExport,
              label: l10n.exportM3u,
              onTap: () async {
                Navigator.pop(ctx);
                final m3u = ref.read(backupRepositoryProvider).exportPlaylistM3u(pl);
                await SharePlus.instance.share(ShareParams(text: m3u, subject: '${pl.name}.m3u'));
              },
            ),
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.trashCan,
              label: l10n.delete,
              iconColor: Colors.redAccent,
              textColor: Colors.redAccent,
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(context, ref, pl);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ReimixDialog(
        title: context.l10n.newPlaylist,
        icon: FontAwesomeIcons.folderPlus,
        body: _CreatePlaylistForm(
          onCreate: (name, cover) =>
              ref.read(playlistProvider.notifier).create(name, coverImagePath: cover),
        ),
      ),
    );
  }

  Future<void> _showRenameDialog(BuildContext context, WidgetRef ref, Playlist pl) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: pl.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.rename,
        icon: FontAwesomeIcons.penToSquare,
        body: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(l10n.save)),
        ],
      ),
    );
    ctrl.dispose();
    if (newName == null || newName.isEmpty) return;
    await ref.read(playlistProvider.notifier).rename(pl.id, newName);
  }

  Future<void> _showImportM3uDialog(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final nameCtrl = TextEditingController();
    final contentCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.importM3u,
        icon: FontAwesomeIcons.fileImport,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                hintText: l10n.playlistNameHint,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: contentCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: l10n.pasteM3uHint,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.create)),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final raw = contentCtrl.text;
    nameCtrl.dispose();
    contentCtrl.dispose();

    if (confirmed != true || name.isEmpty || raw.trim().isEmpty) return;
    final paths = ref.read(backupRepositoryProvider).parseM3uPaths(raw);
    final songs = await ref.read(libraryProvider.future);
    final byPath = {for (final s in songs) s.filePath: s};
    final matched = <Song>[
      for (final p in paths)
        if (byPath[p] != null) byPath[p]!,
    ];

    final pl = await ref.read(playlistProvider.notifier).create(name);
    if (matched.isNotEmpty) {
      await ref.read(playlistProvider.notifier).addSongs(pl.id, matched);
    }
    if (!context.mounted) return;
    showReimixSnackBar(context, l10n.importedSongsCount(matched.length));
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Playlist pl) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.deletePlaylistTitle,
        icon: FontAwesomeIcons.trashCan,
        accentColor: Colors.redAccent,
        body: Text(l10n.deletePlaylistBody(pl.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete, style: const TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(playlistProvider.notifier).delete(pl.id);
    }
  }
}

class _UserPlaylistCard extends StatelessWidget {
  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback onMenuTap;
  final VoidCallback? onQuickPlay;

  const _UserPlaylistCard({
    required this.playlist,
    required this.onTap,
    required this.onMenuTap,
    this.onQuickPlay,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    return GlassmorphicCard(
      borderRadius: 20,
      enableBlur: false,
      padding: const EdgeInsets.all(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _buildCover(colors.accent),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.48),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onMenuTap,
                        child: const Padding(
                          padding: EdgeInsets.all(7),
                          child: FaIcon(
                            FontAwesomeIcons.ellipsisVertical,
                            color: Colors.white,
                            size: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onQuickPlay != null)
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Material(
                        color: colors.accent,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onQuickPlay,
                          child: const Padding(
                            padding: EdgeInsets.all(9),
                            child: FaIcon(FontAwesomeIcons.play, color: Colors.white, size: 10),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              playlist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium(color: colors.textPrimary).copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
            Text(
              l10n.songsCount(playlist.songs.length),
              style: AppTextStyles.labelSmall(color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(Color accent) {
    if (playlist.coverImagePath != null && playlist.coverImagePath!.isNotEmpty) {
      return SongArtwork(
        artPath: playlist.coverImagePath,
        borderRadius: 0,
        accentColor: accent,
        fallbackIcon: FontAwesomeIcons.listUl,
      );
    }
    if (playlist.songs.length >= 4) {
      final first4 = playlist.songs.take(4).toList();
      return GridView.count(
        crossAxisCount: 2,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: first4
            .map(
              (s) => SongArtwork.fromSong(s, borderRadius: 0, accentColor: accent),
            )
            .toList(),
      );
    }
    final first = playlist.songs.firstOrNull;
    return SongArtwork(
      artPath: first?.albumArtPath,
      mediaStoreId: first?.mediaStoreId,
      borderRadius: 0,
      accentColor: accent,
      fallbackIcon: FontAwesomeIcons.listUl,
    );
  }
}

class _CreatePlaylistForm extends StatefulWidget {
  final Future<Playlist> Function(String name, String? coverPath) onCreate;
  const _CreatePlaylistForm({required this.onCreate});

  @override
  State<_CreatePlaylistForm> createState() => _CreatePlaylistFormState();
}

class _CreatePlaylistFormState extends State<_CreatePlaylistForm> {
  final _ctrl = TextEditingController();
  String? _coverPath;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final name = _ctrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.nameEmptyError);
      return;
    }
    if (name.length > 60) {
      setState(() => _error = l10n.nameTooLongError);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.onCreate(name, _coverPath);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: GestureDetector(
            onTap: () async {
              final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
              if (picked != null && mounted) setState(() => _coverPath = picked.path);
            },
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.glassBorder),
              ),
              child: _coverPath != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: Image.file(File(_coverPath!), fit: BoxFit.cover),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FaIcon(FontAwesomeIcons.image, color: colors.accent, size: 22),
                        const SizedBox(height: 6),
                        Text(l10n.addCover, style: AppTextStyles.labelSmall(color: colors.accent)),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _ctrl,
          autofocus: true,
          maxLength: 60,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: l10n.playlistNameHint,
            errorText: _error,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _loading ? null : _submit,
              style: FilledButton.styleFrom(backgroundColor: colors.accent),
              child: Text(l10n.create),
            ),
          ],
        ),
      ],
    );
  }
}
