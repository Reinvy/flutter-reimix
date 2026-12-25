import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/constants/app_dimensions.dart';
import '../../core/theme/app_theme.dart';

/// Mood-aware frosted-glass surface backed by [ReimixThemeColors].
///
/// Set [enableBlur] to `false` inside dense scrolling lists to maintain 60/120fps.
class GlassmorphicCard extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final bool enableBlur;
  final double blurSigma;

  const GlassmorphicCard({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.borderRadius = AppDimensions.radiusCard,
    this.padding,
    this.color,
    this.borderColor,
    this.enableBlur = true,
    this.blurSigma = AppDimensions.blurGlassCard,
  });

  @override
  Widget build(BuildContext context) {
    final ext = ReimixThemeColors.of(context);
    final fill = color ?? ext.glassFill;
    final border = borderColor ?? ext.glassBorder;

    final box = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: enableBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: box,
            )
          : box,
    );
  }
}
