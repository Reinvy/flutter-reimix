import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../providers/player_provider.dart';
import '../../../widgets/reimix_dialog.dart';

/// Shared glassmorphic Sleep Timer dialog used by both Now Playing & Focus Sanctuary.
Future<void> showSleepTimerDialog(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _SleepTimerDialogBody(parentRef: ref),
  );
}

class _SleepTimerDialogBody extends ConsumerStatefulWidget {
  final WidgetRef parentRef;
  const _SleepTimerDialogBody({required this.parentRef});

  @override
  ConsumerState<_SleepTimerDialogBody> createState() => _SleepTimerDialogBodyState();
}

class _SleepTimerDialogBodyState extends ConsumerState<_SleepTimerDialogBody> {
  int _customMinutes = 25;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final sleepLeft = ref.watch(playerProvider.select((s) => s.sleepTimeLeft));
    final sleepEnd = ref.watch(playerProvider.select((s) => s.sleepAtEndOfSong));
    final active = sleepLeft != null || sleepEnd;

    final presets = [5, 15, 30, 45, 60];

    return ReimixDialog(
      title: l10n.sleepTimer,
      icon: FontAwesomeIcons.stopwatch,
      accentColor: colors.accent,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...presets.map(
                (m) => ActionChip(
                  label: Text('$m ${l10n.minutes}'),
                  onPressed: () {
                    widget.parentRef.read(playerProvider.notifier).startSleepTimer(
                      Duration(minutes: m),
                    );
                    Navigator.pop(context);
                  },
                ),
              ),
              ActionChip(
                avatar: FaIcon(FontAwesomeIcons.music, size: 11, color: colors.accent),
                label: Text(l10n.endOfSong),
                onPressed: () {
                  widget.parentRef
                      .read(playerProvider.notifier)
                      .startSleepTimer(Duration.zero, endOfSong: true);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.sp16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.custom, style: AppTextStyles.bodyMedium(color: colors.textSecondary)),
              Text(
                '$_customMinutes ${l10n.minutes}',
                style: AppTextStyles.numeric(fontSize: 13, color: colors.accent),
              ),
            ],
          ),
          Slider(
            value: _customMinutes.toDouble(),
            min: 1,
            max: 120,
            divisions: 119,
            onChanged: (v) => setState(() => _customMinutes = v.round()),
          ),
          FilledButton(
            onPressed: () {
              widget.parentRef.read(playerProvider.notifier).startSleepTimer(
                Duration(minutes: _customMinutes),
              );
              Navigator.pop(context);
            },
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(l10n.setCustom, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          if (active) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                widget.parentRef.read(playerProvider.notifier).cancelSleepTimer();
                Navigator.pop(context);
              },
              icon: const FaIcon(FontAwesomeIcons.xmark, size: 13, color: Colors.redAccent),
              label: Text(l10n.cancelTimer, style: const TextStyle(color: Colors.redAccent)),
            ),
          ],
        ],
      ),
    );
  }
}
