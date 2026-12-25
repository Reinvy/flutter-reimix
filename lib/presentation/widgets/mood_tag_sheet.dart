import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/mood_theme.dart';
import '../../domain/entities/song.dart';
import '../providers/di_providers.dart';
import '../providers/library_provider.dart';
import 'reimix_bottom_sheet.dart';
import 'reimix_snackbar.dart';

/// Opens a sheet to tag one or more [songs] with Reimix [MoodType]s.
Future<void> showMoodTagSheet(
  BuildContext context, {
  required List<Song> songs,
}) {
  return showReimixBottomSheet<void>(
    context: context,
    builder: (_) => _MoodTagSheetBody(songs: songs),
  );
}

class _MoodTagSheetBody extends ConsumerStatefulWidget {
  final List<Song> songs;
  const _MoodTagSheetBody({required this.songs});

  @override
  ConsumerState<_MoodTagSheetBody> createState() => _MoodTagSheetBodyState();
}

class _MoodTagSheetBodyState extends ConsumerState<_MoodTagSheetBody> {
  late final Set<MoodType> _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.songs.length == 1
        ? Set<MoodType>.from(widget.songs.first.moodTags)
        : <MoodType>{};
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final repo = ref.read(songRepositoryProvider);
    for (final s in widget.songs) {
      final target = (s.isOnline || s.id <= 0) ? await repo.upsertSong(s) : s;
      await repo.updateMoodTags(target.id, _selected.toList());
    }
    if (!mounted) return;
    ref.invalidate(libraryProvider);
    Navigator.pop(context);
    showReimixSnackBar(context, context.l10n.moodTagsUpdated);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);

    return Padding(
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
          Text(l10n.moodTags, style: AppTextStyles.titleLarge(color: colors.textPrimary)),
          const SizedBox(height: 6),
          Text(l10n.moodTagsHint, style: AppTextStyles.bodyMedium(color: colors.textSecondary)),
          const SizedBox(height: AppDimensions.sp16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: MoodType.values.map((mood) {
              final moodColor = MoodTheme.of(mood).accent;
              final active = _selected.contains(mood);
              return FilterChip(
                selected: active,
                showCheckmark: false,
                selectedColor: moodColor,
                backgroundColor: colors.glassFill,
                side: BorderSide(
                  color: active ? moodColor : colors.glassBorder,
                  width: 1,
                ),
                avatar: FaIcon(
                  _moodIcon(mood),
                  size: 13,
                  color: active ? Colors.white : moodColor,
                ),
                label: Text(
                  l10n.moodName(mood),
                  style: TextStyle(
                    color: active ? Colors.white : colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selected.add(mood);
                    } else {
                      _selected.remove(mood);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppDimensions.sp20),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(l10n.save, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  FaIconData _moodIcon(MoodType mood) => switch (mood) {
    MoodType.calm => FontAwesomeIcons.mugHot,
    MoodType.sad => FontAwesomeIcons.cloudRain,
    MoodType.energetic => FontAwesomeIcons.bolt,
    MoodType.night => FontAwesomeIcons.moon,
    MoodType.focus => FontAwesomeIcons.brain,
  };
}
