import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../domain/entities/song.dart';
import '../../providers/mood_provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/now_playing/visualizer_view.dart';
import '../../widgets/playlist_picker_sheet.dart';
import '../../widgets/reimix_bottom_sheet.dart';
import '../../widgets/reimix_dialog.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_info_sheet.dart';
import '../../widgets/synced_lyrics_view.dart';
import 'widgets/equalizer_sheet.dart';
import 'widgets/now_playing_controls.dart';
import 'widgets/queue_sheet.dart';
import 'widgets/vinyl_cover_switcher.dart';

/// Reimix 2.0 Studio-grade Now Playing Screen.
///
/// Features real blurred artwork + palette aurora glow, Cover/Vinyl switcher,
/// interactive WaveformSeekbar + A-B loop, Lyrics v2, 3-mode single-ticker
/// Visualizer, live Queue sheet, Equalizer Studio, and Focus Sanctuary shortcut.
class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _visualizerController;
  final Map<String, (Color, Color)> _paletteCache = {};

  Color? _dominantColor;
  Color? _secondaryColor;
  String? _lastArtPath;
  int _currentTab = 0; // 0: Cover/Vinyl, 1: Lyrics, 2: Visualizer

  @override
  void initState() {
    super.initState();
    _visualizerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void dispose() {
    _visualizerController.dispose();
    super.dispose();
  }

  void _syncVisualizerTicker(bool isPlaying) {
    final shouldRun = _currentTab == 2 && isPlaying;
    if (shouldRun && !_visualizerController.isAnimating) {
      _visualizerController.repeat();
    } else if (!shouldRun && _visualizerController.isAnimating) {
      _visualizerController.stop();
    }
  }

  Future<void> _updateDominantColor(String? artPath) async {
    if (artPath == null || artPath.isEmpty || artPath == _lastArtPath) return;
    _lastArtPath = artPath;
    if (_paletteCache.containsKey(artPath)) {
      final (c1, c2) = _paletteCache[artPath]!;
      if (mounted) {
        setState(() {
          _dominantColor = c1;
          _secondaryColor = c2;
        });
      }
      return;
    }

    try {
      final ImageProvider provider = artPath.startsWith('http')
          ? NetworkImage(artPath)
          : FileImage(File(artPath));
      final palette = await PaletteGenerator.fromImageProvider(provider, size: const Size(80, 80));
      final primary = palette.vibrantColor?.color ?? palette.dominantColor?.color;
      final secondary = palette.mutedColor?.color ?? palette.lightVibrantColor?.color;
      if (primary != null) {
        _paletteCache[artPath] = (primary, secondary ?? primary);
        if (mounted) {
          setState(() {
            _dominantColor = primary;
            _secondaryColor = secondary ?? primary;
          });
        }
      }
    } catch (_) {}
  }

  VisualizerStyle _parseVisualizerStyle(String raw) => switch (raw) {
    'aura' => VisualizerStyle.aura,
    'spectrum' => VisualizerStyle.spectrum,
    _ => VisualizerStyle.waves,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mood = ref.watch(moodProvider);
    final moodColors = MoodTheme.of(mood);
    final song = ref.watch(playerProvider.select((s) => s.currentSong));
    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));
    final vinylMode = ref.watch(settingsProvider.select((s) => s.vinylModeEnabled));
    final visModeStr = ref.watch(settingsProvider.select((s) => s.visualizerMode));
    final visStyle = _parseVisualizerStyle(visModeStr);
    final accent = _dominantColor ?? moodColors.accent;

    _syncVisualizerTicker(isPlaying);

    if (song != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updateDominantColor(song.albumArtPath);
      });
    }

    if (song == null) {
      return Scaffold(
        body: AmbientMoodBackground(
          mood: mood,
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(
                    icon: const FaIcon(FontAwesomeIcons.chevronDown, size: 18),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Text(l10n.nothingPlaying, style: AppTextStyles.titleMedium()),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0E0B12),
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 450) {
            Navigator.of(context).maybePop();
          } else if ((details.primaryVelocity ?? 0) < -450) {
            showQueueSheet(context);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Blurred artwork backdrop
            if (song.albumArtPath != null && song.albumArtPath!.isNotEmpty)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                child: SongArtwork.fromSong(song, size: 500, borderRadius: 0, accentColor: accent),
              ),
            // Animated dark aurora overlay so white text always pops
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.42),
                    (_secondaryColor ?? moodColors.orbSecondary).withValues(alpha: 0.25),
                    const Color(0xFF0D0A12).withValues(alpha: 0.88),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
            SafeArea(
              child: OrientationBuilder(
                builder: (context, orientation) {
                  if (orientation == Orientation.landscape) {
                    return _buildLandscape(context, song, isPlaying, vinylMode, visStyle, accent);
                  }
                  return _buildPortrait(context, song, isPlaying, vinylMode, visStyle, accent);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPortrait(
    BuildContext context,
    Song song,
    bool isPlaying,
    bool vinylMode,
    VisualizerStyle visStyle,
    Color accent,
  ) {
    return Column(
      children: [
        _buildTopBar(context, song, accent),
        const SizedBox(height: 6),
        _buildTabSwitcher(context, accent),
        Expanded(
          child: _currentTab == 0
              ? GestureDetector(
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v < -300) {
                      ref.read(playerProvider.notifier).skipToNext();
                    } else if (v > 300) {
                      ref.read(playerProvider.notifier).skipToPrevious();
                    }
                  },
                  child: Center(
                    child: SingleChildScrollView(
                      child: VinylCoverSwitcher(
                        song: song,
                        isPlaying: isPlaying,
                        vinylMode: vinylMode,
                        accentColor: accent,
                        onToggleMode: () => ref
                            .read(settingsProvider.notifier)
                            .update((s) => s.copyWith(vinylModeEnabled: !vinylMode)),
                      ),
                    ),
                  ),
                )
              : _currentTab == 1
                  ? const SyncedLyricsView()
                  : _buildVisualizerArea(context, isPlaying, visStyle, accent),
        ),
        const SizedBox(height: 8),
        NowPlayingControls(song: song, accentColor: accent),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildLandscape(
    BuildContext context,
    Song song,
    bool isPlaying,
    bool vinylMode,
    VisualizerStyle visStyle,
    Color accent,
  ) {
    return Column(
      children: [
        _buildTopBar(context, song, accent),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: VinylCoverSwitcher(
                      song: song,
                      isPlaying: isPlaying,
                      vinylMode: vinylMode,
                      accentColor: accent,
                      onToggleMode: () => ref
                          .read(settingsProvider.notifier)
                          .update((s) => s.copyWith(vinylModeEnabled: !vinylMode)),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    _buildTabSwitcher(context, accent),
                    Expanded(
                      child: _currentTab == 1
                          ? const SyncedLyricsView()
                          : _currentTab == 2
                              ? _buildVisualizerArea(context, isPlaying, visStyle, accent)
                              : const SizedBox.shrink(),
                    ),
                    NowPlayingControls(song: song, accentColor: accent),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context, Song song, Color accent) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.sp8),
      child: Row(
        children: [
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.chevronDown, size: 18, color: Colors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  l10n.nowPlaying.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                if (song.album != null && song.album!.isNotEmpty)
                  Text(
                    song.album!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.focusMode,
            icon: const FaIcon(FontAwesomeIcons.spa, size: 16, color: Colors.white),
            onPressed: () => context.push(AppRoutes.focusMode),
          ),
          IconButton(
            tooltip: l10n.equalizer,
            icon: const FaIcon(FontAwesomeIcons.sliders, size: 16, color: Colors.white),
            onPressed: () => showEqualizerSheet(context),
          ),
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.ellipsisVertical, size: 16, color: Colors.white),
            onPressed: () => _showMoreSheet(context, song),
          ),
        ],
      ),
    );
  }

  Widget _buildTabSwitcher(BuildContext context, Color accent) {
    final l10n = context.l10n;
    final labels = [l10n.coverTab, l10n.lyrics, l10n.visualizer];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(labels.length, (i) {
          final selected = _currentTab == i;
          return GestureDetector(
            onTap: () => setState(() => _currentTab = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? accent : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildVisualizerArea(
    BuildContext context,
    bool isPlaying,
    VisualizerStyle style,
    Color accent,
  ) {
    final l10n = context.l10n;
    final styles = [
      (VisualizerStyle.waves, 'waves', l10n.visualizerWaves),
      (VisualizerStyle.aura, 'aura', l10n.visualizerAura),
      (VisualizerStyle.spectrum, 'spectrum', l10n.visualizerSpectrum),
    ];

    return Column(
      children: [
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: styles.map((item) {
            final (st, key, label) = item;
            final active = st == style;
            return ChoiceChip(
              selected: active,
              showCheckmark: false,
              selectedColor: accent,
              backgroundColor: Colors.white.withValues(alpha: 0.12),
              side: BorderSide.none,
              label: Text(
                label,
                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              onSelected: (_) =>
                  ref.read(settingsProvider.notifier).update((s) => s.copyWith(visualizerMode: key)),
            );
          }).toList(),
        ),
        Expanded(
          child: VisualizerView(
            isPlaying: isPlaying,
            controller: _visualizerController,
            accentColor: accent,
            style: style,
          ),
        ),
      ],
    );
  }

  void _showMoreSheet(BuildContext context, Song song) {
    final l10n = context.l10n;
    showReimixBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.circlePlus,
              label: l10n.addToPlaylist,
              onTap: () {
                Navigator.pop(ctx);
                showPlaylistPickerSheet(context, songs: [song]);
              },
            ),
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.circleInfo,
              label: '${l10n.songInfo} / ${l10n.editTags}',
              onTap: () {
                Navigator.pop(ctx);
                showSongInfoSheet(context, song: song);
              },
            ),
            ReimixDialogMenuItem(
              icon: FontAwesomeIcons.listUl,
              label: l10n.queue,
              onTap: () {
                Navigator.pop(ctx);
                showQueueSheet(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
