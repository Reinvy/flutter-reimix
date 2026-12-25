import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/library_provider.dart';
import '../../providers/mood_provider.dart';
import '../../widgets/ambient_mood_background.dart';
import '../../widgets/glassmorphic_card.dart';
import 'albums_tab.dart';
import 'artists_tab.dart';
import 'folders_tab.dart';
import 'songs_tab.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _filterCtrl = TextEditingController();
  String _filterQuery = '';

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  String _totalDurationLabel(int totalMs) {
    final hours = totalMs ~/ 3600000;
    final mins = (totalMs % 3600000) ~/ 60000;
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = ReimixThemeColors.of(context);
    final mood = ref.watch(moodProvider);
    final libraryState = ref.watch(libraryProvider);
    final songs = libraryState.value ?? const [];
    final totalMs = songs.fold<int>(0, (sum, s) => sum + s.durationMs);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        body: AmbientMoodBackground(
          mood: mood,
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──────────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.screenPaddingH,
                    AppDimensions.sp16,
                    AppDimensions.screenPaddingH,
                    AppDimensions.sp8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.library,
                              style: AppTextStyles.headlineLarge(color: colors.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              songs.isEmpty
                                  ? l10n.librarySubtitle
                                  : '${l10n.songsCount(songs.length)} • ${_totalDurationLabel(totalMs)}',
                              style: AppTextStyles.bodySmall(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      _LibraryScanButton(
                        isLoading: libraryState.isLoading,
                        accentColor: colors.accent,
                      ),
                    ],
                  ),
                ),

                // ── Inline Filter Bar ───────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenPaddingH,
                    vertical: 6,
                  ),
                  child: GlassmorphicCard(
                    borderRadius: 16,
                    enableBlur: false,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: _filterCtrl,
                      onChanged: (v) => setState(() => _filterQuery = v.trim().toLowerCase()),
                      style: AppTextStyles.bodyMedium(color: colors.textPrimary),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 11),
                        hintText: l10n.filterHint,
                        hintStyle: AppTextStyles.bodyMedium(color: colors.textSecondary),
                        icon: FaIcon(
                          FontAwesomeIcons.magnifyingGlass,
                          size: 13,
                          color: colors.textSecondary,
                        ),
                        suffixIcon: _filterQuery.isNotEmpty
                            ? IconButton(
                                icon: FaIcon(
                                  FontAwesomeIcons.xmark,
                                  size: 13,
                                  color: colors.textSecondary,
                                ),
                                onPressed: () {
                                  _filterCtrl.clear();
                                  setState(() => _filterQuery = '');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                ),

                // ── Capsule Tab Bar ─────────────────────────────────────────
                Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenPaddingH,
                    vertical: AppDimensions.sp8,
                  ),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.glassFill,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.glassBorder, width: 0.8),
                  ),
                  child: TabBar(
                    dividerColor: Colors.transparent,
                    indicator: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: colors.accent,
                      boxShadow: [
                        BoxShadow(
                          color: colors.accent.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelColor: Colors.white,
                    unselectedLabelColor: colors.textSecondary,
                    labelStyle: AppTextStyles.labelSmall().copyWith(fontWeight: FontWeight.w800),
                    unselectedLabelStyle: AppTextStyles.labelSmall().copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    tabs: [
                      Tab(text: l10n.songs),
                      Tab(text: l10n.albums),
                      Tab(text: l10n.artists),
                      Tab(text: l10n.folders),
                    ],
                  ),
                ),

                if (libraryState.hasError)
                  MaterialBanner(
                    backgroundColor: colors.surfaceElevated,
                    leading: FaIcon(FontAwesomeIcons.folderOpen, color: colors.accent, size: 18),
                    content: Text(
                      l10n.storagePermissionBanner,
                      style: AppTextStyles.bodySmall(color: colors.textPrimary),
                    ),
                    actions: [
                      TextButton(
                        onPressed: openAppSettings,
                        child: Text(l10n.openSettings, style: TextStyle(color: colors.accent)),
                      ),
                    ],
                  ),

                Expanded(
                  child: TabBarView(
                    children: [
                      SongsTab(filterQuery: _filterQuery),
                      AlbumsTab(filterQuery: _filterQuery),
                      ArtistsTab(filterQuery: _filterQuery),
                      FoldersTab(filterQuery: _filterQuery),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryScanButton extends ConsumerStatefulWidget {
  final bool isLoading;
  final Color accentColor;
  const _LibraryScanButton({required this.isLoading, required this.accentColor});

  @override
  ConsumerState<_LibraryScanButton> createState() => _LibraryScanButtonState();
}

class _LibraryScanButtonState extends ConsumerState<_LibraryScanButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    if (widget.isLoading) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _LibraryScanButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading) {
      _ctrl.repeat();
    } else {
      _ctrl.stop();
      _ctrl.reset();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlassmorphicCard(
      width: 42,
      height: 42,
      borderRadius: 14,
      enableBlur: false,
      child: RotationTransition(
        turns: _ctrl,
        child: IconButton(
          tooltip: context.l10n.rescanLibrary,
          icon: FaIcon(FontAwesomeIcons.arrowsRotate, size: 15, color: widget.accentColor),
          onPressed: widget.isLoading ? null : () => ref.read(libraryProvider.notifier).scan(),
        ),
      ),
    );
  }
}
