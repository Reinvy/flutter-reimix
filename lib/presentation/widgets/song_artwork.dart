import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:on_audio_query_pluse/on_audio_query.dart' hide SongModel;

import '../../core/theme/mood_theme.dart';
import '../../domain/entities/song.dart';

/// Unified artwork widget for all songs, albums, playlists, and covers.
///
/// Resolution order:
/// 1. Network URL (`http://` / `https://`) via [CachedNetworkImage].
/// 2. Existing local file via [Image.file].
/// 3. MediaStore embedded artwork via [QueryArtworkWidget] when [mediaStoreId] > 0.
/// 4. Mood-tinted gradient fallback icon (never infinite shimmer).
class SongArtwork extends StatelessWidget {
  /// Disabled in headless widget tests to avoid platform channel errors.
  static bool enablePlatformArtwork = true;

  final String? artPath;
  final int? mediaStoreId;
  final double size;
  final double? width;
  final double? height;
  final double borderRadius;
  final bool isCircular;
  final bool isPlaying;
  final FaIconData fallbackIcon;
  final Color? accentColor;
  final String? heroTag;

  const SongArtwork({
    super.key,
    this.artPath,
    this.mediaStoreId,
    this.size = 52,
    this.width,
    this.height,
    this.borderRadius = 14,
    this.isCircular = false,
    this.isPlaying = false,
    this.fallbackIcon = FontAwesomeIcons.music,
    this.accentColor,
    this.heroTag,
  });

  factory SongArtwork.fromSong(
    Song song, {
    Key? key,
    double size = 52,
    double? width,
    double? height,
    double borderRadius = 14,
    bool isCircular = false,
    bool isPlaying = false,
    Color? accentColor,
    String? heroTag,
  }) {
    return SongArtwork(
      key: key,
      artPath: song.albumArtPath,
      mediaStoreId: song.mediaStoreId,
      size: size,
      width: width,
      height: height,
      borderRadius: borderRadius,
      isCircular: isCircular,
      isPlaying: isPlaying,
      accentColor: accentColor,
      heroTag: heroTag,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = width ?? size;
    final h = height ?? size;
    final accent = accentColor ?? Theme.of(context).colorScheme.tertiary;

    Widget content = SizedBox(
      width: w,
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildImage(context, w, h, accent),
          if (isPlaying)
            Container(
              color: Colors.black.withValues(alpha: 0.48),
              child: Center(
                child: FaIcon(
                  FontAwesomeIcons.chartSimple,
                  color: Colors.white,
                  size: (w < h ? w : h) * 0.36,
                ),
              ),
            ),
        ],
      ),
    );

    if (isCircular) {
      content = ClipOval(child: content);
    } else {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      );
    }

    if (heroTag != null) {
      return Hero(tag: heroTag!, child: content);
    }
    return content;
  }

  Widget _buildImage(BuildContext context, double w, double h, Color accent) {
    final path = artPath?.trim();
    if (path != null && path.isNotEmpty) {
      if (path.startsWith('http://') || path.startsWith('https://')) {
        return CachedNetworkImage(
          imageUrl: path,
          width: w,
          height: h,
          fit: BoxFit.cover,
          fadeInDuration: const Duration(milliseconds: 200),
          placeholder: (_, _) => _fallback(accent, w, h),
          errorWidget: (_, _, _) => _fallback(accent, w, h),
        );
      }
      final file = File(path);
      return Image.file(
        file,
        width: w,
        height: h,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(accent, w, h),
      );
    }

    final storeId = mediaStoreId;
    final supportsPlatformArt =
        enablePlatformArtwork &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (supportsPlatformArt && storeId != null && storeId > 0) {
      return QueryArtworkWidget(
        id: storeId,
        type: ArtworkType.AUDIO,
        artworkFit: BoxFit.cover,
        artworkWidth: w,
        artworkHeight: h,
        artworkBorder: BorderRadius.zero,
        keepOldArtwork: true,
        nullArtworkWidget: _fallback(accent, w, h),
      );
    }

    return _fallback(accent, w, h);
  }

  Widget _fallback(Color accent, double w, double h) {
    final iconSize = ((w < h ? w : h) * 0.36).clamp(14.0, 56.0);
    final secondary = Color.lerp(accent, MoodTheme.of(MoodType.night).accent, 0.35) ?? accent;
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.72),
            secondary.withValues(alpha: 0.45),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: FaIcon(
          fallbackIcon,
          color: Colors.white.withValues(alpha: 0.90),
          size: iconSize,
        ),
      ),
    );
  }
}
