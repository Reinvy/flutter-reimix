import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/library_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_dialog.dart';

class PermissionScreen extends ConsumerStatefulWidget {
  const PermissionScreen({super.key});

  @override
  ConsumerState<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends ConsumerState<PermissionScreen>
    with SingleTickerProviderStateMixin {
  bool _isRequesting = false;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _requestPermission() async {
    setState(() => _isRequesting = true);

    try {
      PermissionStatus audioStatus = PermissionStatus.granted;
      if (Platform.isAndroid) {
        final audioReq = await Permission.audio.request();
        if (audioReq.isGranted) {
          audioStatus = audioReq;
        } else {
          // Fallback for Android 12 and below where READ_EXTERNAL_STORAGE is used.
          final storageReq = await Permission.storage.request();
          audioStatus = storageReq.isGranted ? storageReq : audioReq;
        }
      } else if (Platform.isIOS) {
        audioStatus = await Permission.mediaLibrary.request();
      }

      // Notification permission is strictly optional — never blocks onboarding.
      await Permission.notification.request();

      if (!mounted) return;
      if (audioStatus.isGranted) {
        await _completeOnboarding(scanLocal: true);
        return;
      }

      setState(() => _isRequesting = false);
      if (audioStatus.isPermanentlyDenied) {
        _showSettingsDialog();
      } else {
        _showRationaleDialog();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isRequesting = false);
      _showRationaleDialog();
    }
  }

  Future<void> _completeOnboarding({required bool scanLocal}) async {
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingComplete: true));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppStrings.prefOnboardingComplete, true);
    } catch (_) {}

    if (scanLocal) {
      await ref.read(libraryProvider.notifier).scan();
    }
    if (!mounted) return;
    context.go(AppRoutes.homeIndex);
  }

  void _showSettingsDialog() {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.permissionDeniedTitle,
        icon: FontAwesomeIcons.circleExclamation,
        body: Text(l10n.permissionDeniedBody, style: const TextStyle(height: 1.4)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _completeOnboarding(scanLocal: false);
            },
            child: Text(l10n.skip),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              openAppSettings();
            },
            child: Text(l10n.openSettings),
          ),
        ],
      ),
    );
  }

  void _showRationaleDialog() {
    final l10n = context.l10n;
    showDialog<void>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.permissionRetryTitle,
        icon: FontAwesomeIcons.circleQuestion,
        body: Text(l10n.permissionRetryBody, style: const TextStyle(height: 1.4)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _completeOnboarding(scanLocal: false);
            },
            child: Text(l10n.skip),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _requestPermission();
            },
            child: Text(l10n.retry),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final mood = ref.watch(moodProvider);

    return Scaffold(
      body: AmbientMoodBackground(
        mood: mood,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.screenPaddingH,
              vertical: AppDimensions.sp24,
            ),
            child: Column(
              children: [
                const Spacer(),
                ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [colors.accent, colors.secondaryAccent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colors.accent.withValues(alpha: 0.40),
                          blurRadius: 34,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: FaIcon(FontAwesomeIcons.headphones, size: 54, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimensions.sp24),
                Text(
                  l10n.permissionTitle,
                  style: AppTextStyles.headlineLarge(color: colors.textPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppDimensions.sp12),
                Text(
                  l10n.permissionSubtext,
                  style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppDimensions.sp24),
                GlassmorphicCard(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _HighlightRow(
                        icon: FontAwesomeIcons.compactDisc,
                        text: l10n.permissionHighlightLocal,
                        colors: colors,
                      ),
                      const SizedBox(height: 12),
                      _HighlightRow(
                        icon: FontAwesomeIcons.wandMagicSparkles,
                        text: l10n.permissionHighlightMood,
                        colors: colors,
                      ),
                      const SizedBox(height: 12),
                      _HighlightRow(
                        icon: FontAwesomeIcons.sliders,
                        text: l10n.permissionHighlightStudio,
                        colors: colors,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: _isRequesting ? null : _requestPermission,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusButtonPrimary),
                      ),
                    ),
                    child: _isRequesting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Text(
                            l10n.grantAccess,
                            style: AppTextStyles.titleMedium(color: Colors.white).copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _isRequesting ? null : () => _completeOnboarding(scanLocal: false),
                  icon: FaIcon(FontAwesomeIcons.earthAmericas, size: 14, color: colors.accent),
                  label: Text(
                    l10n.skipBrowseOnline,
                    style: AppTextStyles.titleMedium(color: colors.accent).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: AppDimensions.sp12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightRow extends StatelessWidget {
  final FaIconData icon;
  final String text;
  final ReimixThemeColors colors;

  const _HighlightRow({required this.icon, required this.text, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(child: FaIcon(icon, size: 14, color: colors.accent)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodyMedium(color: colors.textPrimary).copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
