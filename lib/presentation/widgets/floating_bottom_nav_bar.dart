import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'glassmorphic_card.dart';

/// Sleek floating capsule bottom navigation bar with active glow capsule,
/// localized labels/tooltips, and haptic selection feedback.
class FloatingBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const FloatingBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);

    final items = [
      (
        inactiveIcon: FontAwesomeIcons.house,
        activeIcon: FontAwesomeIcons.solidHouse,
        label: l10n.navHome,
      ),
      (
        inactiveIcon: FontAwesomeIcons.music,
        activeIcon: FontAwesomeIcons.music,
        label: l10n.navLibrary,
      ),
      (
        inactiveIcon: FontAwesomeIcons.listUl,
        activeIcon: FontAwesomeIcons.listUl,
        label: l10n.navPlaylists,
      ),
      (
        inactiveIcon: FontAwesomeIcons.earthAmericas,
        activeIcon: FontAwesomeIcons.earthAmericas,
        label: l10n.navOnline,
      ),
      (
        inactiveIcon: FontAwesomeIcons.magnifyingGlass,
        activeIcon: FontAwesomeIcons.magnifyingGlass,
        label: l10n.navSearch,
      ),
    ];

    return Container(
      height: 66,
      margin: const EdgeInsets.symmetric(horizontal: AppDimensions.screenPaddingH, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: GlassmorphicCard(
        borderRadius: 26,
        blurSigma: 18,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / items.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  left: selectedIndex * itemWidth + 5,
                  width: itemWidth - 10,
                  top: 8,
                  bottom: 8,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(items.length, (index) {
                    final item = items[index];
                    final isSelected = selectedIndex == index;
                    final fg = isSelected ? colors.accent : colors.textSecondary;

                    return Expanded(
                      child: Tooltip(
                        message: item.label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onTap(index);
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                duration: const Duration(milliseconds: 180),
                                scale: isSelected ? 1.12 : 1.0,
                                child: FaIcon(
                                  isSelected ? item.activeIcon : item.inactiveIcon,
                                  color: fg,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.labelSmall(color: fg).copyWith(
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
