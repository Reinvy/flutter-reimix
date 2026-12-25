import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/entities/lyrics.dart';
import '../../domain/entities/song.dart';
import '../providers/lyrics_provider.dart';
import '../providers/player_provider.dart';
import 'reimix_dialog.dart';
import 'reimix_snackbar.dart';

/// Interactive Lyrics v2 view designed for Now Playing's dark atmospheric canvas:
/// - Auto-loads on mount & track change
/// - High-contrast light typography legible in BOTH Light & Dark app modes
/// - Tap any synced line to seek immediately
/// - Share lyric quote & Edit/Paste custom lyrics
class SyncedLyricsView extends ConsumerStatefulWidget {
  const SyncedLyricsView({super.key});

  @override
  ConsumerState<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends ConsumerState<SyncedLyricsView> {
  final _scrollCtrl = ScrollController();
  int _lastActiveIndex = -1;
  int? _lastLoadedSongId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final song = ref.read(playerProvider).currentSong;
      if (song != null) {
        _lastLoadedSongId = song.id;
        ref.read(lyricsProvider.notifier).loadLyrics(song);
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _sourceLabel(AppLocalizations l10n, Lyrics lyrics) {
    if (!lyrics.hasSynced) return l10n.lyricsSourcePlain;
    return switch (lyrics.source) {
      LyricsSource.cache => l10n.lyricsSourceCache,
      LyricsSource.lrcFile => l10n.lyricsSourceLrc,
      LyricsSource.lrclib => l10n.lyricsSourceLrclib,
      LyricsSource.custom => l10n.lyricsSourceCustom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lyricsState = ref.watch(lyricsProvider);
    final song = ref.watch(playerProvider.select((s) => s.currentSong));
    final position = ref.watch(playerProvider.select((s) => s.position));
    final accent = Theme.of(context).colorScheme.tertiary;

    if (song != null && song.id != _lastLoadedSongId) {
      _lastLoadedSongId = song.id;
      _lastActiveIndex = -1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(lyricsProvider.notifier).loadLyrics(song);
      });
    }

    if (song == null) return const SizedBox.shrink();

    return Column(
      children: [
        // Top mini toolbar: source badge + Edit + Reload
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH),
          child: Row(
            children: [
              if (lyricsState.lyrics != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _sourceLabel(l10n, lyricsState.lyrics!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              if (lyricsState.lyrics?.hasSynced == true)
                Flexible(
                  child: Text(
                    l10n.tapLineToSeek,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                  ),
                ),
              const Spacer(),
              IconButton(
                tooltip: l10n.editLyrics,
                icon: const FaIcon(FontAwesomeIcons.penToSquare, size: 14, color: Colors.white70),
                onPressed: () => _showEditLyricsDialog(context, song, lyricsState.lyrics),
              ),
              IconButton(
                tooltip: l10n.retry,
                icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 14, color: Colors.white70),
                onPressed: () =>
                    ref.read(lyricsProvider.notifier).loadLyrics(song, forceRefresh: true),
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildBody(context, l10n, song, lyricsState, position, accent),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    Song song,
    LyricsState lyricsState,
    Duration position,
    Color accent,
  ) {
    if (lyricsState.isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    if (lyricsState.notFound || lyricsState.lyrics == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FaIcon(FontAwesomeIcons.alignCenter, size: 38, color: Colors.white38),
              const SizedBox(height: 12),
              Text(
                l10n.noLyrics,
                style: AppTextStyles.titleMedium(color: Colors.white70),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                    ),
                    onPressed: () =>
                        ref.read(lyricsProvider.notifier).loadLyrics(song, forceRefresh: true),
                    icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 12),
                    label: Text(l10n.retry),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _showEditLyricsDialog(context, song, null),
                    icon: const FaIcon(FontAwesomeIcons.penToSquare, size: 12),
                    label: Text(l10n.editLyrics),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final lyrics = lyricsState.lyrics!;
    if (!lyrics.hasSynced) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: SelectableText(
          lyrics.plainText ?? '',
          textAlign: TextAlign.center,
          style: AppTextStyles.titleMedium(color: Colors.white.withValues(alpha: 0.92)).copyWith(
            height: 1.9,
            fontSize: 16,
          ),
        ),
      );
    }

    final lines = lyrics.syncedLines!;
    int activeIndex = -1;
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= position) {
        activeIndex = i;
      } else {
        break;
      }
    }

    if (activeIndex != _lastActiveIndex && activeIndex >= 0) {
      _lastActiveIndex = activeIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollCtrl.hasClients) return;
        final target = ((activeIndex * 66.0) - 130.0).clamp(
          0.0,
          _scrollCtrl.position.maxScrollExtent,
        );
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      });
    }

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
      itemCount: lines.length,
      itemBuilder: (context, i) {
        final line = lines[i];
        final isActive = i == activeIndex;
        final isPast = i < activeIndex;
        final textColor = isActive
            ? Colors.white
            : isPast
                ? Colors.white.withValues(alpha: 0.42)
                : Colors.white.withValues(alpha: 0.65);

        return InkWell(
          onTap: () => ref.read(playerProvider.notifier).seek(line.timestamp),
          onLongPress: () => _shareQuote(context, song, line.text),
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive ? accent.withValues(alpha: 0.22) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 260),
              style: AppTextStyles.titleMedium(color: textColor).copyWith(
                fontSize: isActive ? 19 : 15,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                height: 1.35,
              ),
              child: Text(
                line.text.isEmpty ? '♪' : line.text,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _shareQuote(BuildContext context, Song song, String quote) async {
    if (quote.trim().isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: '"${quote.trim()}"\n— ${song.title}${song.artist != null ? ' (${song.artist})' : ''}',
        ),
      );
    } catch (_) {
      if (context.mounted) showReimixSnackBar(context, quote);
    }
  }

  Future<void> _showEditLyricsDialog(BuildContext context, Song song, Lyrics? existing) async {
    final l10n = context.l10n;
    final initial = existing?.syncedLines != null
        ? existing!.syncedLines!
            .map((l) {
              final m = l.timestamp.inMinutes.toString().padLeft(2, '0');
              final s = (l.timestamp.inSeconds % 60).toString().padLeft(2, '0');
              final ms = (l.timestamp.inMilliseconds % 1000).toString().padLeft(3, '0');
              return '[$m:$s.$ms]${l.text}';
            })
            .join('\n')
        : (existing?.plainText ?? '');

    final ctrl = TextEditingController(text: initial);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.editLyrics,
        icon: FontAwesomeIcons.penToSquare,
        body: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: ctrl,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: l10n.pasteLyricsHint,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == null || saved.trim().isEmpty || !mounted) return;
    await ref.read(lyricsProvider.notifier).saveCustomLyrics(song, saved);
    if (!context.mounted) return;
    showReimixSnackBar(context, l10n.lyricsSaved);
  }
}
