import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import 'glassmorphic_card.dart';

/// A glassmorphic dialog template styled with Reimix 2.0 theme tokens.
class ReimixDialog extends StatelessWidget {
  final String title;
  final FaIconData? icon;
  final Widget? body;
  final List<Widget>? actions;
  final Color? accentColor;

  const ReimixDialog({
    super.key,
    required this.title,
    this.icon,
    this.body,
    this.actions,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    final activeAccent = accentColor ?? colors.accent;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: GlassmorphicCard(
        borderRadius: 24,
        blurSigma: 20,
        padding: const EdgeInsets.all(AppDimensions.sp20),
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: activeAccent.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: FaIcon(icon, color: activeAccent, size: 16),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sp12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: AppTextStyles.titleLarge(color: colors.textPrimary).copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              if (body != null) ...[
                const SizedBox(height: AppDimensions.sp16),
                Flexible(child: body!),
              ],
              if (actions != null && actions!.isNotEmpty) ...[
                const SizedBox(height: AppDimensions.sp20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: actions!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom-styled list item for options inside [ReimixDialog] or sheets.
class ReimixDialogMenuItem extends StatelessWidget {
  final FaIconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? textColor;
  final Color? iconColor;
  final Widget? trailing;

  const ReimixDialogMenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.textColor,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = ReimixThemeColors.of(context);
    final activeTextColor = textColor ?? colors.textPrimary;
    final activeIconColor = iconColor ?? colors.accent;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.divider.withValues(alpha: 0.5), width: 0.8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          splashColor: activeIconColor.withValues(alpha: 0.12),
          highlightColor: activeIconColor.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Center(child: FaIcon(icon, color: activeIconColor, size: 15)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.titleMedium(color: activeTextColor).copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
