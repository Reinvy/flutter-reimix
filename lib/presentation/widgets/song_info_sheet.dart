import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/mood_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../providers/di_providers.dart';
import '../providers/library_provider.dart';
import 'reimix_bottom_sheet.dart';
import 'reimix_snackbar.dart';
import 'song_artwork.dart';

/// Shows rich metadata for [song] with an inline Edit Tags mode persisted to ObjectBox.
Future<void> showSongInfoSheet(
  BuildContext context, {
  required Song song,
  bool startInEditMode = false,
}) {
  return showReimixBottomSheet<void>(
    context: context,
    builder: (_) => _SongInfoBody(song: song, startInEditMode: startInEditMode),
  );
}

class _SongInfoBody extends ConsumerStatefulWidget {
  final Song song;
  final bool startInEditMode;
  const _SongInfoBody({required this.song, required this.startInEditMode});

  @override
  ConsumerState<_SongInfoBody> createState() => _SongInfoBodyState();
}

class _SongInfoBodyState extends ConsumerState<_SongInfoBody> {
  late bool _editing;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _artistCtrl;
  late final TextEditingController _albumCtrl;
  late final TextEditingController _genreCtrl;
  late final TextEditingController _yearCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _editing = widget.startInEditMode;
    _titleCtrl = TextEditingController(text: widget.song.title);
    _artistCtrl = TextEditingController(text: widget.song.artist ?? '');
    _albumCtrl = TextEditingController(text: widget.song.album ?? '');
    _genreCtrl = TextEditingController(text: widget.song.genre ?? '');
    _yearCtrl = TextEditingController(text: widget.song.year?.toString() ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _genreCtrl.dispose();
    _yearCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);

    final repo = ref.read(songRepositoryProvider);
    final target = (widget.song.isOnline || widget.song.id <= 0)
        ? await repo.upsertSong(widget.song)
        : widget.song;

    await repo.updateMetadata(
      target.id,
      title: title,
      artist: _artistCtrl.text,
      album: _albumCtrl.text,
      genre: _genreCtrl.text,
      year: int.tryParse(_yearCtrl.text.trim()),
    );

    if (!mounted) return;
    ref.invalidate(libraryProvider);
    Navigator.pop(context);
    showReimixSnackBar(context, context.l10n.tagsSaved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final s = widget.song;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenPaddingH,
        AppDimensions.sp8,
        AppDimensions.screenPaddingH,
        AppDimensions.sp24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SongArtwork.fromSong(s, size: 58, borderRadius: 14),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _editing ? l10n.editTags : l10n.songInfo,
                      style: AppTextStyles.titleLarge(color: colors.textPrimary),
                    ),
                    Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: _editing ? l10n.cancel : l10n.editTags,
                icon: FaIcon(
                  _editing ? FontAwesomeIcons.xmark : FontAwesomeIcons.penToSquare,
                  size: 16,
                  color: colors.accent,
                ),
                onPressed: () => setState(() => _editing = !_editing),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.sp16),
          if (_editing) ...[
            _field(l10n.fieldTitle, _titleCtrl, colors),
            _field(l10n.fieldArtist, _artistCtrl, colors),
            _field(l10n.fieldAlbum, _albumCtrl, colors),
            Row(
              children: [
                Expanded(child: _field(l10n.fieldGenre, _genreCtrl, colors)),
                const SizedBox(width: 12),
                SizedBox(
                  width: 110,
                  child: _field(l10n.fieldYear, _yearCtrl, colors, isNumber: true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              icon: const FaIcon(FontAwesomeIcons.floppyDisk, size: 14),
              label: Text(l10n.save, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ] else ...[
            _infoRow(l10n.fieldArtist, s.artist ?? l10n.unknownArtist, colors),
            _infoRow(l10n.fieldAlbum, s.album ?? l10n.unknownAlbum, colors),
            if (s.genre != null && s.genre!.isNotEmpty)
              _infoRow(l10n.fieldGenre, s.genre!, colors),
            if (s.year != null && s.year! > 0) _infoRow(l10n.fieldYear, '${s.year}', colors),
            _infoRow(l10n.fieldDuration, formatDuration(Duration(milliseconds: s.durationMs)), colors),
            _infoRow(l10n.fieldPlays, '${s.playCount}', colors),
            _infoRow(
              l10n.fieldListened,
              formatDuration(Duration(milliseconds: s.totalListenedMs)),
              colors,
            ),
            if (s.moodTags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: s.moodTags
                    .map(
                      (m) => Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: MoodTheme.of(m).accent.withValues(alpha: 0.16),
                        label: Text(
                          l10n.moodName(m),
                          style: TextStyle(
                            color: MoodTheme.of(m).accent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 10),
            Text(l10n.fieldPath, style: AppTextStyles.labelSmall(color: colors.textSecondary)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.textPrimary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                s.filePath,
                style: AppTextStyles.labelSmall(color: colors.textSecondary).copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl,
    ReimixThemeColors colors, {
    bool isNumber = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        style: AppTextStyles.titleMedium(color: colors.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: colors.glassFill,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.glassBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.accent, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, ReimixThemeColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: AppTextStyles.labelSmall(color: colors.textSecondary)),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
