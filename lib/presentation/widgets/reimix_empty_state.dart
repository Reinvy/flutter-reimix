import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_theme.dart';

/// Polished empty/error state with glowing icon circle, message, and optional CTA.
class ReimixEmptyState extends StatelessWidget {
  final FaIconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final FaIconData? actionIcon;
  final VoidCallback? onAction;

  const ReimixEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.sp32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.accent.withValues(alpha: 0.14),
                border: Border.all(color: colors.accent.withValues(alpha: 0.25), width: 1),
              ),
              child: Center(
                child: FaIcon(icon, size: 30, color: colors.accent),
              ),
            ),
            const SizedBox(height: AppDimensions.sp16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleLarge(color: colors.textPrimary),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppDimensions.sp8),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppDimensions.sp20),
              FilledButton.icon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
                icon: FaIcon(actionIcon ?? FontAwesomeIcons.arrowsRotate, size: 14),
                label: Text(actionLabel!, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
