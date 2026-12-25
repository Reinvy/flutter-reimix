import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../presentation/providers/di_providers.dart';
import '../../presentation/providers/error_log_provider.dart';
import '../../presentation/providers/mood_provider.dart';
import '../../presentation/providers/player_provider.dart';
import '../../presentation/providers/settings_provider.dart';
import '../../presentation/screens/focus_mode/focus_mode_screen.dart';
import '../../presentation/screens/home/home_screen.dart';
import '../../presentation/screens/library/library_detail_screen.dart';
import '../../presentation/screens/library/library_screen.dart';
import '../../presentation/screens/now_playing/now_playing_screen.dart';
import '../../presentation/screens/onboarding/permission_screen.dart';
import '../../presentation/screens/online/online_music_screen.dart';
import '../../presentation/screens/playlist/playlist_detail_screen.dart';
import '../../presentation/screens/playlist/playlists_screen.dart';
import '../../presentation/screens/search/search_screen.dart';
import '../../presentation/screens/settings/settings_screen.dart';
import '../../presentation/screens/splash/splash_screen.dart';
import '../../presentation/screens/stats/stats_screen.dart';
import '../../presentation/widgets/breath_overlay.dart';
import '../../presentation/widgets/floating_bottom_nav_bar.dart';
import '../../presentation/widgets/mini_player.dart';
import '../../presentation/widgets/pulse_ripple_overlay.dart';
import '../../presentation/widgets/rain_overlay.dart';
import '../../presentation/widgets/reimix_snackbar.dart';
import '../../presentation/widgets/sakura_overlay.dart';
import '../../presentation/widgets/star_overlay.dart';
import '../errors/app_exceptions.dart';
import '../l10n/app_localizations.dart';
import '../theme/mood_theme.dart';
import '../utils/notification_service.dart';

/// Named route constants
class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String permission = '/onboarding/permission';
  static const String home = '/home';
  static const String homeIndex = '/home/index';
  static const String library = '/library';
  static const String libraryDetail = '/library/detail/:type';
  static const String playlists = '/playlists';
  static const String playlistDetail = '/playlists/detail/:id';
  static const String playlistSmart = '/playlists/smart/:type';
  static const String online = '/online';
  static const String search = '/search';
  static const String nowPlaying = '/now-playing';
  static const String focusMode = '/focus-mode';
  static const String stats = '/stats';
  static const String settings = '/settings';
}

Page<T> _buildPage<T>(GoRouterState state, Widget child) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  routes: [
    GoRoute(
      path: AppRoutes.splash,
      pageBuilder: (context, state) => _buildPage(state, const SplashScreen()),
    ),
    GoRoute(
      path: AppRoutes.permission,
      pageBuilder: (context, state) => _buildPage(state, const PermissionScreen()),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => _MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              redirect: (context, state) =>
                  state.matchedLocation == AppRoutes.home ? AppRoutes.homeIndex : null,
              routes: [
                GoRoute(path: 'index', builder: (context, state) => const HomeScreen()),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.library,
              builder: (context, state) => const LibraryScreen(),
              routes: [
                GoRoute(
                  path: 'detail/:type',
                  builder: (context, state) {
                    final type = state.pathParameters['type'] ?? 'album';
                    final name = state.uri.queryParameters['name'] ?? '';
                    final subtitle = state.uri.queryParameters['subtitle'];
                    return LibraryDetailScreen(
                      title: name,
                      type: type,
                      subtitle: subtitle,
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.playlists,
              builder: (context, state) => const PlaylistsScreen(),
              routes: [
                GoRoute(
                  path: 'detail/:id',
                  builder: (context, state) => PlaylistDetailScreen(
                    playlistId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                  ),
                ),
                GoRoute(
                  path: 'smart/:type',
                  builder: (context, state) =>
                      PlaylistDetailScreen(smartType: state.pathParameters['type']),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.online,
              builder: (context, state) => const OnlineMusicScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.search,
              builder: (context, state) => const SearchScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.nowPlaying,
      pageBuilder: (context, state) => _buildPage(state, const NowPlayingScreen()),
    ),
    GoRoute(
      path: AppRoutes.focusMode,
      pageBuilder: (context, state) => _buildPage(state, const FocusModeScreen()),
    ),
    GoRoute(
      path: AppRoutes.stats,
      pageBuilder: (context, state) => _buildPage(state, const StatsScreen()),
    ),
    GoRoute(
      path: AppRoutes.settings,
      pageBuilder: (context, state) => _buildPage(state, const SettingsScreen()),
    ),
  ],
);

class _MainShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;
  const _MainShell({required this.navigationShell});

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  Widget _moodOverlay(MoodType mood, bool enabled, Widget child) {
    if (!enabled) return child;
    return switch (mood) {
      MoodType.calm => SakuraOverlay(child: child),
      MoodType.sad => RainOverlay(child: child),
      MoodType.energetic => PulseRippleOverlay(child: child),
      MoodType.night => StarOverlay(child: child),
      MoodType.focus => BreathOverlay(child: child),
    };
  }

  @override
  void initState() {
    super.initState();
    NotificationService.instance.init();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(libraryWasRebuiltProvider)) {
        showReimixSnackBar(
          context,
          context.l10n.libraryRebuilt,
          duration: const Duration(seconds: 4),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mood = ref.watch(moodProvider);
    final overlayEnabled = ref.watch(settingsProvider.select((s) => s.moodOverlayEnabled));

    // Keep error log active to capture playback exceptions.
    ref.listen<List<ErrorLogEntry>>(errorLogProvider, (_, _) {});

    // Contextual localized audio error handling.
    ref.listen<AsyncValue<AudioException>>(audioErrorStreamProvider, (_, next) {
      next.whenData((err) {
        if (!mounted) return;
        final l10n = context.l10n;
        final lower = err.message.toLowerCase();
        final String message;
        var shouldSkip = false;

        switch (err.type) {
          case AudioErrorType.network:
            message = l10n.audioErrorNetwork;
          case AudioErrorType.streamUnavailable:
            message = l10n.audioErrorStreamUnavailable;
          case AudioErrorType.missingFile:
            message = l10n.audioErrorMissing;
            shouldSkip = true;
          case AudioErrorType.playbackFailed:
          case AudioErrorType.unknown:
            final isNetwork = lower.contains('stream') || lower.contains('youtube');
            final isMissing = lower.contains('missing') || lower.contains('not found');
            message = isNetwork
                ? l10n.audioErrorNetwork
                : (isMissing ? l10n.audioErrorMissing : l10n.audioErrorSkip);
            shouldSkip = isMissing;
        }

        showReimixSnackBar(
          context,
          message,
          isError: true,
          duration: const Duration(seconds: 3),
        );

        if (shouldSkip) {
          ref.read(playerProvider.notifier).skipToNext();
        }
      });
    });

    // Global sleep timer ended notification.
    ref.listen<Duration?>(playerProvider.select((s) => s.sleepTimeLeft), (prev, next) {
      if (prev != null && prev > Duration.zero && next == Duration.zero) {
        final l10n = context.l10n;
        NotificationService.instance.showSleepTimerEnded(
          title: l10n.appName,
          body: l10n.sleepTimerEnded,
        );
      }
    });

    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      extendBody: true,
      body: _moodOverlay(
        mood,
        overlayEnabled,
        Stack(
          children: [
            widget.navigationShell,
            Positioned(
              left: 0,
              right: 0,
              bottom: 88 + bottomPad,
              child: const MiniPlayer(),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomPad,
              child: FloatingBottomNavBar(
                selectedIndex: widget.navigationShell.currentIndex,
                onTap: (i) => widget.navigationShell.goBranch(
                  i,
                  initialLocation: i == widget.navigationShell.currentIndex,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
