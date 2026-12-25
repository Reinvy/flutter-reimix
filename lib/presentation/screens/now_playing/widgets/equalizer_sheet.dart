import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../providers/equalizer_provider.dart';
import '../../../widgets/reimix_bottom_sheet.dart';

Future<void> showEqualizerSheet(BuildContext context) {
  return showReimixBottomSheet<void>(
    context: context,
    builder: (_) => const _EqualizerSheetBody(),
  );
}

class _EqualizerSheetBody extends ConsumerWidget {
  const _EqualizerSheetBody();

  static const _fallbackFreqs = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];

  String _formatHz(double hz) {
    if (hz >= 1000) return '${(hz / 1000).toStringAsFixed(hz >= 10000 ? 0 : 1)}kHz';
    return '${hz.round()}Hz';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final eq = ref.watch(equalizerProvider);
    final notifier = ref.read(equalizerProvider.notifier);

    final presets = [...equalizerPresets.keys, 'custom'];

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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.equalizer, style: AppTextStyles.titleLarge(color: colors.textPrimary)),
                    Text(
                      l10n.equalizerSubtitle,
                      style: AppTextStyles.bodySmall(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: eq.enabled,
                onChanged: eq.supported ? notifier.setEnabled : null,
              ),
            ],
          ),
          if (!eq.supported) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  FaIcon(FontAwesomeIcons.circleInfo, size: 14, color: colors.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.eqUnsupported,
                      style: AppTextStyles.bodySmall(color: colors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.sp16),
          // Preset chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets.map((preset) {
              final selected = eq.preset == preset;
              return ChoiceChip(
                selected: selected,
                showCheckmark: false,
                selectedColor: colors.accent,
                label: Text(
                  l10n.eqPresetLabel(preset),
                  style: TextStyle(
                    color: selected ? Colors.white : colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                onSelected: (_) => notifier.applyPreset(preset),
              );
            }).toList(),
          ),
          const SizedBox(height: AppDimensions.sp20),
          // Vertical Band Sliders
          SizedBox(
            height: 185,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(eq.bandLevelsDb.length, (i) {
                final bandInfo = i < eq.bands.length ? eq.bands[i] : null;
                final minDb = bandInfo?.minDb ?? -15.0;
                final maxDb = bandInfo?.maxDb ?? 15.0;
                final gain = eq.bandLevelsDb[i].clamp(minDb, maxDb);
                final label = bandInfo != null
                    ? _formatHz(bandInfo.centerFrequencyHz)
                    : (i < _fallbackFreqs.length ? _fallbackFreqs[i] : 'B${i + 1}');

                return Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${gain >= 0 ? '+' : ''}${gain.round()}',
                        style: AppTextStyles.numeric(fontSize: 10.5, color: colors.accent),
                      ),
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: -1,
                          child: Slider(
                            value: gain,
                            min: minDb,
                            max: maxDb,
                            onChanged: eq.enabled && eq.supported
                                ? (val) => notifier.setBandLevel(i, val)
                                : null,
                          ),
                        ),
                      ),
                      Text(label, style: AppTextStyles.labelSmall(color: colors.textSecondary).copyWith(fontSize: 10)),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: AppDimensions.sp16),
          // Loudness Booster
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.loudnessBooster,
                style: AppTextStyles.titleMedium(color: colors.textPrimary),
              ),
              Text(
                '+${(eq.loudnessGainMb / 100).toStringAsFixed(1)} dB',
                style: AppTextStyles.numeric(fontSize: 12, color: colors.accent),
              ),
            ],
          ),
          Slider(
            value: eq.loudnessGainMb.toDouble(),
            min: 0,
            max: 1500,
            divisions: 30,
            onChanged: eq.enabled && eq.supported
                ? (v) => notifier.setLoudnessGainMb(v.round())
                : null,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: notifier.reset,
              icon: FaIcon(FontAwesomeIcons.rotateLeft, size: 12, color: colors.textSecondary),
              label: Text(l10n.reset, style: TextStyle(color: colors.textSecondary)),
            ),
          ),
        ],
      ),
    );
  }
}
