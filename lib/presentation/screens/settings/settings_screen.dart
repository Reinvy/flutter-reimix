import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_theme.dart';
import '../../providers/di_providers.dart';
import '../../providers/error_log_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import '../../widgets/reimix_dialog.dart';
import '../../widgets/reimix_section_header.dart';
import '../../widgets/reimix_snackbar.dart';
import '../now_playing/widgets/equalizer_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _version = '—';
  String _build = '—';
  int _cacheBytes = 0;
  bool _cacheLoading = true;
  bool _isScanning = false;
  bool _isBackingUp = false;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
    _loadCacheSize();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _version = info.version;
        _build = info.buildNumber;
      });
    } catch (_) {}
  }

  Future<void> _loadCacheSize() async {
    try {
      final bytes = await ref.read(audioHandlerProvider).getCacheSizeBytes();
      if (!mounted) return;
      setState(() {
        _cacheBytes = bytes;
        _cacheLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cacheBytes = 0;
        _cacheLoading = false;
      });
    }
  }

  Future<void> _clearAudioCache() async {
    final l10n = context.l10n;
    try {
      await ref.read(audioHandlerProvider).clearAudioCache();
      if (!mounted) return;
      showReimixSnackBar(context, l10n.cacheCleared);
      await _loadCacheSize();
    } catch (e) {
      if (!mounted) return;
      showReimixSnackBar(context, '$e', isError: true);
    }
  }

  Future<void> _clearLyricsCache() async {
    final l10n = context.l10n;
    try {
      await ref.read(lyricsRepositoryProvider).clearCache();
      if (!mounted) return;
      showReimixSnackBar(context, l10n.lyricsCacheCleared);
    } catch (e) {
      if (!mounted) return;
      showReimixSnackBar(context, '$e', isError: true);
    }
  }

  Future<void> _rescanLibrary() async {
    final l10n = context.l10n;
    setState(() => _isScanning = true);
    await ref.read(libraryProvider.notifier).scan();
    if (!mounted) return;
    setState(() => _isScanning = false);
    showReimixSnackBar(context, l10n.libraryScanned);
  }

  Future<void> _exportBackup() async {
    setState(() => _isBackingUp = true);
    try {
      final json = await ref.read(backupRepositoryProvider).exportBackupJson();
      await SharePlus.instance.share(
        ShareParams(text: json, subject: 'Reimix Backup'),
      );
    } catch (e) {
      if (!mounted) return;
      showReimixSnackBar(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  void _showRestoreBackupDialog() {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final controller = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.restoreBackup,
        icon: FontAwesomeIcons.fileImport,
        accentColor: colors.accent,
        body: TextField(
          controller: controller,
          maxLines: 6,
          style: AppTextStyles.bodySmall(color: colors.textPrimary)
              .copyWith(fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: l10n.restoreBackupHint,
            hintStyle: AppTextStyles.bodySmall(color: colors.textSecondary),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel, style: TextStyle(color: colors.textSecondary)),
          ),
          FilledButton(
            onPressed: () async {
              final raw = controller.text.trim();
              if (raw.isEmpty) return;
              Navigator.pop(ctx);
              try {
                await ref.read(backupRepositoryProvider).importBackupJson(raw);
                if (!mounted) return;
                ref.read(settingsProvider.notifier).refreshFromStorage();
                ref.invalidate(libraryProvider);
                ref.invalidate(playlistProvider);
                showReimixSnackBar(context, l10n.backupRestored);
              } catch (_) {
                if (!mounted) return;
                showReimixSnackBar(context, l10n.backupInvalid, isError: true);
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
            ),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final settings = ref.watch(settingsProvider);
    final themeMode = ref.watch(themeProvider);
    final activeMood = ref.watch(moodProvider);
    final activeLocale = settings.localeCode;
    final settingsNotifier = ref.read(settingsProvider.notifier);

    final cacheMb = _cacheBytes / (1024 * 1024);
    final cacheRatio = settings.maxCacheSizeMb > 0
        ? (cacheMb / settings.maxCacheSizeMb).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      body: AmbientMoodBackground(
        mood: activeMood,
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                pinned: false,
                floating: true,
                leading: IconButton(
                  tooltip: l10n.close,
                  icon: FaIcon(FontAwesomeIcons.chevronLeft, size: 18, color: colors.textPrimary),
                  onPressed: () => context.pop(),
                ),
                title: Text(
                  l10n.settings,
                  style: AppTextStyles.headlineMedium(color: colors.textPrimary)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenPaddingH,
                  0,
                  AppDimensions.screenPaddingH,
                  180,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // ── 1. Appearance ──────────────────────────────────────────
                    ReimixSectionHeader(
                      title: l10n.sectionAppearance,
                      padding: const EdgeInsets.symmetric(vertical: AppDimensions.sp12),
                    ),
                    GlassmorphicCard(
                      enableBlur: false,
                      borderRadius: 24,
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(AppDimensions.sp16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.theme,
                                  style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    _ThemeMiniCard(
                                      label: l10n.themeLight,
                                      icon: FontAwesomeIcons.sun,
                                      isSelected: themeMode == ThemeMode.light,
                                      previewBg: const Color(0xFFFFF8FA),
                                      previewCard: Colors.white,
                                      colors: colors,
                                      onTap: () => ref
                                          .read(themeProvider.notifier)
                                          .setTheme(ThemeMode.light),
                                    ),
                                    const SizedBox(width: 10),
                                    _ThemeMiniCard(
                                      label: l10n.themeSystem,
                                      icon: FontAwesomeIcons.mobileScreen,
                                      isSelected: themeMode == ThemeMode.system,
                                      previewBg: colors.accent.withValues(alpha: 0.2),
                                      previewCard: colors.surfaceElevated,
                                      colors: colors,
                                      onTap: () => ref
                                          .read(themeProvider.notifier)
                                          .setTheme(ThemeMode.system),
                                    ),
                                    const SizedBox(width: 10),
                                    _ThemeMiniCard(
                                      label: l10n.themeDark,
                                      icon: FontAwesomeIcons.moon,
                                      isSelected: themeMode == ThemeMode.dark,
                                      previewBg: const Color(0xFF14131B),
                                      previewCard: const Color(0xFF232132),
                                      colors: colors,
                                      onTap: () => ref
                                          .read(themeProvider.notifier)
                                          .setTheme(ThemeMode.dark),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.all(AppDimensions.sp16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.language,
                                  style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _ChoicePill(
                                      label: l10n.langSystem,
                                      isSelected: activeLocale == 'system',
                                      colors: colors,
                                      onTap: () => ref
                                          .read(localeProvider.notifier)
                                          .setLocaleCode('system'),
                                    ),
                                    const SizedBox(width: 8),
                                    _ChoicePill(
                                      label: l10n.langEnglish,
                                      isSelected: activeLocale == 'en',
                                      colors: colors,
                                      onTap: () =>
                                          ref.read(localeProvider.notifier).setLocaleCode('en'),
                                    ),
                                    const SizedBox(width: 8),
                                    _ChoicePill(
                                      label: l10n.langIndonesian,
                                      isSelected: activeLocale == 'id',
                                      colors: colors,
                                      onTap: () =>
                                          ref.read(localeProvider.notifier).setLocaleCode('id'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.all(AppDimensions.sp16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.defaultMood,
                                  style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: MoodType.values
                                      .map(
                                        (m) => _MoodSwatchPill(
                                          mood: m,
                                          label: l10n.moodName(m),
                                          isSelected: activeMood == m,
                                          colors: colors,
                                          onTap: () =>
                                              ref.read(moodProvider.notifier).setMood(m),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          _SettingsSwitchTile(
                            icon: FontAwesomeIcons.wandMagicSparkles,
                            title: l10n.moodOverlayToggle,
                            subtitle: l10n.moodOverlaySub,
                            value: settings.moodOverlayEnabled,
                            colors: colors,
                            onChanged: (val) =>
                                settingsNotifier.update((s) => s.copyWith(moodOverlayEnabled: val)),
                          ),
                          const Divider(height: 1),
                          _SettingsSwitchTile(
                            icon: FontAwesomeIcons.compactDisc,
                            title: l10n.vinylModeDefault,
                            subtitle: l10n.vinylModeSub,
                            value: settings.vinylModeEnabled,
                            colors: colors,
                            onChanged: (val) =>
                                settingsNotifier.update((s) => s.copyWith(vinylModeEnabled: val)),
                          ),
                        ],
                      ),
                    ),

                    // ── 2. Audio & Playback ───────────────────────────────────
                    ReimixSectionHeader(
                      title: l10n.sectionAudio,
                      padding: const EdgeInsets.fromLTRB(0, AppDimensions.sp24, 0, AppDimensions.sp12),
                    ),
                    GlassmorphicCard(
                      enableBlur: false,
                      borderRadius: 24,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SettingsActionTile(
                            icon: FontAwesomeIcons.sliders,
                            title: l10n.equalizer,
                            subtitle:
                                '${l10n.eqPresetLabel(settings.equalizerPreset)} · ${l10n.equalizerSubtitle}',
                            colors: colors,
                            onTap: () => showEqualizerSheet(context),
                          ),
                          const Divider(height: 1),
                          _SettingsSwitchTile(
                            icon: FontAwesomeIcons.headphones,
                            title: l10n.audioFocusBehavior,
                            subtitle: l10n.audioFocusSub,
                            value: settings.audioFocusPause,
                            colors: colors,
                            onChanged: (val) =>
                                settingsNotifier.update((s) => s.copyWith(audioFocusPause: val)),
                          ),
                          const Divider(height: 1),
                          _SettingsSwitchTile(
                            icon: FontAwesomeIcons.clockRotateLeft,
                            title: l10n.restoreSession,
                            subtitle: l10n.restoreSessionSub,
                            value: settings.restoreLastSession,
                            colors: colors,
                            onChanged: (val) => settingsNotifier.update(
                              (s) => s.copyWith(restoreLastSession: val),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── 3. Online & Storage ───────────────────────────────────
                    ReimixSectionHeader(
                      title: l10n.sectionOnline,
                      padding: const EdgeInsets.fromLTRB(0, AppDimensions.sp24, 0, AppDimensions.sp12),
                    ),
                    GlassmorphicCard(
                      enableBlur: false,
                      borderRadius: 24,
                      padding: const EdgeInsets.all(AppDimensions.sp16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.streamingQuality,
                            style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.streamingQualitySub,
                            style: AppTextStyles.bodySmall(color: colors.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _ChoicePill(
                                label: l10n.qualityAuto,
                                isSelected: settings.streamingQuality == 'auto',
                                colors: colors,
                                onTap: () => settingsNotifier.update(
                                  (s) => s.copyWith(streamingQuality: 'auto'),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _ChoicePill(
                                label: l10n.qualityLow,
                                isSelected: settings.streamingQuality == 'low',
                                colors: colors,
                                onTap: () => settingsNotifier.update(
                                  (s) => s.copyWith(streamingQuality: 'low'),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _ChoicePill(
                                label: l10n.qualityMedium,
                                isSelected: settings.streamingQuality == 'medium',
                                colors: colors,
                                onTap: () => settingsNotifier.update(
                                  (s) => s.copyWith(streamingQuality: 'medium'),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _ChoicePill(
                                label: l10n.qualityHigh,
                                isSelected: settings.streamingQuality == 'high',
                                colors: colors,
                                onTap: () => settingsNotifier.update(
                                  (s) => s.copyWith(streamingQuality: 'high'),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 28),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                l10n.maxDiskCache,
                                style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                    .copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${settings.maxCacheSizeMb} MB',
                                style: AppTextStyles.numeric(fontSize: 14, color: colors.accent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.maxDiskCacheSub,
                            style: AppTextStyles.bodySmall(color: colors.textSecondary),
                          ),
                          Slider(
                            value: settings.maxCacheSizeMb.clamp(100, 2000).toDouble(),
                            min: 100,
                            max: 2000,
                            divisions: 19,
                            label: '${settings.maxCacheSizeMb} MB',
                            onChanged: (val) => settingsNotifier.update(
                              (s) => s.copyWith(maxCacheSizeMb: val.round()),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _cacheLoading
                                    ? '…'
                                    : '${cacheMb.toStringAsFixed(1)} MB / ${settings.maxCacheSizeMb} MB',
                                style: AppTextStyles.numeric(fontSize: 12, color: colors.textSecondary),
                              ),
                              Text(
                                '${(cacheRatio * 100).round()}%',
                                style: AppTextStyles.numeric(fontSize: 12, color: colors.accent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: cacheRatio,
                              minHeight: 7,
                              backgroundColor: colors.accent.withValues(alpha: 0.14),
                              valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _clearAudioCache,
                                  icon: const FaIcon(FontAwesomeIcons.trashCan, size: 12),
                                  label: Text(l10n.clearAudioCache, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Theme.of(context).colorScheme.error,
                                    side: BorderSide(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error
                                          .withValues(alpha: 0.4),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _clearLyricsCache,
                                  icon: const FaIcon(FontAwesomeIcons.fileLines, size: 12),
                                  label: Text(l10n.clearLyricsCache, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: colors.accent,
                                    side: BorderSide(color: colors.accent.withValues(alpha: 0.4)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // ── 4. Library & Scanning ─────────────────────────────────
                    ReimixSectionHeader(
                      title: l10n.sectionLibrary,
                      padding: const EdgeInsets.fromLTRB(0, AppDimensions.sp24, 0, AppDimensions.sp12),
                    ),
                    GlassmorphicCard(
                      enableBlur: false,
                      borderRadius: 24,
                      padding: const EdgeInsets.all(AppDimensions.sp16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.minDuration,
                                  style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${settings.scanMinDurationSeconds}s',
                                style: AppTextStyles.numeric(fontSize: 14, color: colors.accent),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.minDurationSub(settings.scanMinDurationSeconds),
                            style: AppTextStyles.bodySmall(color: colors.textSecondary),
                          ),
                          Slider(
                            value: settings.scanMinDurationSeconds.clamp(0, 120).toDouble(),
                            min: 0,
                            max: 120,
                            divisions: 12,
                            label: '${settings.scanMinDurationSeconds}s',
                            onChanged: (val) => settingsNotifier.update(
                              (s) => s.copyWith(scanMinDurationSeconds: val.round()),
                            ),
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                l10n.excludedFolders,
                                style: AppTextStyles.titleMedium(color: colors.textPrimary)
                                    .copyWith(fontWeight: FontWeight.w700),
                              ),
                              IconButton(
                                tooltip: l10n.add,
                                icon: FaIcon(
                                  FontAwesomeIcons.folderPlus,
                                  size: 17,
                                  color: colors.accent,
                                ),
                                onPressed: () => _showAddFolderDialog(settings.excludedFolders),
                              ),
                            ],
                          ),
                          if (settings.excludedFolders.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                l10n.noExcludedFolders,
                                style: AppTextStyles.bodySmall(color: colors.textSecondary)
                                    .copyWith(fontStyle: FontStyle.italic),
                              ),
                            )
                          else
                            ...settings.excludedFolders.map(
                              (path) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: FaIcon(
                                  FontAwesomeIcons.folderOpen,
                                  size: 14,
                                  color: colors.textSecondary,
                                ),
                                title: Text(
                                  path,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySmall(color: colors.textPrimary),
                                ),
                                trailing: IconButton(
                                  tooltip: l10n.remove,
                                  icon: FaIcon(
                                    FontAwesomeIcons.trashCan,
                                    size: 13,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  onPressed: () {
                                    final next = List<String>.from(settings.excludedFolders)
                                      ..remove(path);
                                    settingsNotifier.update(
                                      (s) => s.copyWith(excludedFolders: next),
                                    );
                                  },
                                ),
                              ),
                            ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isScanning ? null : _rescanLibrary,
                              icon: _isScanning
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const FaIcon(FontAwesomeIcons.arrowsRotate, size: 13),
                              label: Text(l10n.rescanLibrary),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.accent,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── 5. Backup & Restore ───────────────────────────────────
                    ReimixSectionHeader(
                      title: l10n.sectionBackup,
                      padding: const EdgeInsets.fromLTRB(0, AppDimensions.sp24, 0, AppDimensions.sp12),
                    ),
                    GlassmorphicCard(
                      enableBlur: false,
                      borderRadius: 24,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SettingsActionTile(
                            icon: FontAwesomeIcons.fileExport,
                            title: l10n.exportBackup,
                            subtitle: l10n.playlists,
                            colors: colors,
                            trailing: _isBackingUp
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : null,
                            onTap: _isBackingUp ? null : _exportBackup,
                          ),
                          const Divider(height: 1),
                          _SettingsActionTile(
                            icon: FontAwesomeIcons.fileImport,
                            title: l10n.restoreBackup,
                            subtitle: l10n.restoreBackupHint,
                            colors: colors,
                            onTap: _showRestoreBackupDialog,
                          ),
                        ],
                      ),
                    ),

                    // ── 6. Insights & About ───────────────────────────────────
                    ReimixSectionHeader(
                      title: l10n.sectionAbout,
                      padding: const EdgeInsets.fromLTRB(0, AppDimensions.sp24, 0, AppDimensions.sp12),
                    ),
                    GlassmorphicCard(
                      enableBlur: false,
                      borderRadius: 24,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SettingsActionTile(
                            icon: FontAwesomeIcons.chartSimple,
                            title: l10n.stats,
                            subtitle: l10n.timeframe7d,
                            colors: colors,
                            onTap: () => context.push(AppRoutes.stats),
                          ),
                          const Divider(height: 1),
                          _SettingsActionTile(
                            icon: FontAwesomeIcons.bug,
                            title: l10n.errorLog,
                            subtitle: l10n.errorLogSub,
                            colors: colors,
                            onTap: _showErrorLogDialog,
                          ),
                          const Divider(height: 1),
                          _SettingsActionTile(
                            icon: FontAwesomeIcons.circleInfo,
                            title: l10n.appName,
                            subtitle: 'v$_version ($_build)',
                            colors: colors,
                            showChevron: false,
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddFolderDialog(List<String> current) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final controller = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.excludedFolders,
        icon: FontAwesomeIcons.folderMinus,
        accentColor: colors.accent,
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.excludeFolderHint,
              style: AppTextStyles.bodySmall(color: colors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              style: AppTextStyles.bodyMedium(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: '/Ringtones',
                hintStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel, style: TextStyle(color: colors.textSecondary)),
          ),
          FilledButton(
            onPressed: () {
              final path = controller.text.trim();
              if (path.isNotEmpty && !current.contains(path)) {
                ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(excludedFolders: [...s.excludedFolders, path]));
              }
              Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
            ),
            child: Text(l10n.add),
          ),
        ],
      ),
    );
  }

  void _showErrorLogDialog() {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);

    showDialog<void>(
      context: context,
      builder: (ctx) => ReimixDialog(
        title: l10n.errorLog,
        icon: FontAwesomeIcons.bug,
        accentColor: colors.accent,
        body: Consumer(
          builder: (context, ref, _) {
            final logs = ref.watch(errorLogProvider);
            if (logs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FaIcon(FontAwesomeIcons.circleCheck, size: 32, color: colors.accent),
                    const SizedBox(height: 12),
                    Text(
                      l10n.noErrorsLogged,
                      style: AppTextStyles.titleMedium(color: colors.textPrimary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.noErrorsSub,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall(color: colors.textSecondary),
                    ),
                  ],
                ),
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final text = logs
                            .map(
                              (l) =>
                                  '[${l.timestamp.toIso8601String()}] ${l.message}${l.details != null ? '\n${l.details}' : ''}',
                            )
                            .join('\n\n');
                        await Clipboard.setData(ClipboardData(text: text));
                        if (!context.mounted) return;
                        showReimixSnackBar(context, l10n.copied);
                      },
                      icon: FaIcon(FontAwesomeIcons.copy, size: 12, color: colors.accent),
                      label: Text(l10n.copyAll, style: TextStyle(color: colors.accent)),
                    ),
                    TextButton.icon(
                      onPressed: () => ref.read(errorLogProvider.notifier).clearLogs(),
                      icon: FaIcon(
                        FontAwesomeIcons.trashCan,
                        size: 12,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      label: Text(
                        l10n.clearLogs,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 1),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: logs.length,
                    separatorBuilder: (_, _) => const Divider(height: 12),
                    itemBuilder: (_, idx) {
                      final log = logs[idx];
                      final hh = log.timestamp.hour.toString().padLeft(2, '0');
                      final mm = log.timestamp.minute.toString().padLeft(2, '0');
                      final ss = log.timestamp.second.toString().padLeft(2, '0');
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$hh:$mm:$ss',
                            style: AppTextStyles.numeric(fontSize: 11, color: colors.textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            log.message,
                            style: AppTextStyles.bodySmall(color: colors.textPrimary)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (log.details != null && log.details!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              log.details!,
                              style: AppTextStyles.bodySmall(color: colors.textSecondary)
                                  .copyWith(fontFamily: 'monospace', fontSize: 11),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.close, style: TextStyle(color: colors.accent)),
          ),
        ],
      ),
    );
  }
}

// ── Reusable Settings Components ─────────────────────────────────────────────

class _ThemeMiniCard extends StatelessWidget {
  final String label;
  final FaIconData icon;
  final bool isSelected;
  final Color previewBg;
  final Color previewCard;
  final ReimixThemeColors colors;
  final VoidCallback onTap;

  const _ThemeMiniCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.previewBg,
    required this.previewCard,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelected ? colors.accent.withValues(alpha: 0.14) : colors.glassFill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? colors.accent : colors.glassBorder,
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: [
              Container(
                height: 36,
                width: double.infinity,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: previewBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      height: 6,
                      width: 22,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    Container(
                      height: 10,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: previewCard,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FaIcon(
                    icon,
                    size: 11,
                    color: isSelected ? colors.accent : colors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSmall(
                        color: isSelected ? colors.accent : colors.textPrimary,
                      ).copyWith(fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final ReimixThemeColors colors;
  final VoidCallback onTap;

  const _ChoicePill({
    required this.label,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? colors.accent : colors.glassFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? colors.accent : colors.glassBorder,
            ),
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.labelSmall(
                color: isSelected ? Colors.white : colors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodSwatchPill extends StatelessWidget {
  final MoodType mood;
  final String label;
  final bool isSelected;
  final ReimixThemeColors colors;
  final VoidCallback onTap;

  const _MoodSwatchPill({
    required this.mood,
    required this.label,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final moodColor = MoodTheme.of(mood).accent;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? moodColor.withValues(alpha: 0.18) : colors.glassFill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? moodColor : colors.glassBorder,
            width: isSelected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: moodColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelSmall(
                color: isSelected ? moodColor : colors.textPrimary,
              ).copyWith(fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  final FaIconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ReimixThemeColors colors;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.sp16,
        vertical: 4,
      ),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(child: FaIcon(icon, size: 15, color: colors.accent)),
      ),
      title: Text(
        title,
        style: AppTextStyles.titleMedium(color: colors.textPrimary)
            .copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        style: AppTextStyles.bodySmall(color: colors.textSecondary),
      ),
      trailing: Switch.adaptive(
        value: value,
        activeThumbColor: colors.accent,
        onChanged: onChanged,
      ),
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  final FaIconData icon;
  final String title;
  final String subtitle;
  final ReimixThemeColors colors;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showChevron;

  const _SettingsActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
    this.onTap,
    this.trailing,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.sp16,
        vertical: 4,
      ),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(child: FaIcon(icon, size: 15, color: colors.accent)),
      ),
      title: Text(
        title,
        style: AppTextStyles.titleMedium(color: colors.textPrimary)
            .copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.bodySmall(color: colors.textSecondary),
      ),
      trailing: trailing ??
          (showChevron
              ? FaIcon(FontAwesomeIcons.chevronRight, size: 13, color: colors.textSecondary)
              : null),
    );
  }
}
