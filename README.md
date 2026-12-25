# Reimix 2.0

A mood-based, offline-first local & online music player built with **Flutter 3.50.1**, **Dart 3.14**, **Clean Architecture**, **Riverpod 3.x**, and **ObjectBox 5.3**.

---

## Highlights & Features

- **Atmospheric Mood UI (Reimix 2.0)** — Dynamic aurora mesh backdrop (`AmbientMoodBackground`), `ReimixThemeColors` (`ThemeExtension`), floating capsule navigation bar, morphing `MiniPlayer` with progress glow & marquee text, and 5 reactive moods (`Calm`, `Sad`, `Energetic`, `Night`, `Focus`).
- **Multi-Language Support (EN / ID)** — Complete English and Bahasa Indonesia localization (`AppLocalizations` / `context.l10n`) with live switcher (`System`, `English`, `Indonesia`).
- **Studio Now Playing** — Cover Art / spinning Vinyl Disc switcher, deterministic `WaveformSeekbar` with drag timestamp bubble & A-B loop markers, real blurred album-art background, Speed & Pitch controls, Lyrics v2 (auto-load, local sidecar `.lrc`, LRCLIB `/api/get` + `/api/search`, tap-to-seek, Share Quote, custom lyrics editor), 3-mode single-ticker visualizer (`Waves`, `Aura`, `Spectrum`), and live reorderable Queue sheet.
- **Audio Engine & Android Equalizer** — `just_audio` 0.10 + `audio_service` background playback, `AndroidEqualizer` (8 presets + custom bands), `AndroidLoudnessEnhancer`, lazy YouTube queue placeholders, anti-infinite-skip guard, and automatic last-session restoration.
- **Focus Sanctuary & Listening Insights** — Sleep Timer (with volume fade & End of Song), Pomodoro Focus Timer (25/5 & 50/10 with persisted completed sessions), Guided Breathing (`Box 4-4-4-4` & `Relax 4-7-8`), plus a Wrapped-style Listening Insights dashboard (`7 Days`, `30 Days`, `All Time`, peak hour, time-of-day rhythm, recent history timeline).
- **Library, Playlists & M3U** — MediaStore album art (`on_audio_query`), mood tagging & auto Mood Mixes, inline metadata Tag Editor, multi-select batch actions, Bento Home, drag-to-reorder Playlists with persisted order, and M3U export/import.
- **Online Hub & Download Manager** — YouTube Music mood/genre radios, trending carousel with pull-to-refresh & retry, debounced autocomplete suggestions, concurrent download queue (max 3 active) with speed/ETA/cancel/retry & completion notifications.
- **Settings Studio & Backup/Restore** — Reactive visual Theme Mini-Cards, streaming quality & LRU disk cache usage bar, library scan threshold & excluded folders, one-tap rescan, JSON Backup Export/Restore, and Error Log dialog with Copy All.

---

## Architecture

```
lib/
├── core/            # Constants, theme, MoodTheme, GoRouter shell, EN/ID l10n, utilities
├── domain/          # Pure immutable entities, repository contracts, use cases
├── data/            # ObjectBox models, mappers, datasources (MediaStore, Audio, YouTube), repository impls
└── presentation/    # Manual Riverpod 3.x providers/notifiers, screens, reusable widgets
```

- **State Management**: Manual Riverpod 3.5 (`Notifier`/`AsyncNotifier`, no codegen, no `legacy.dart`, `ref.mounted` guards after `await`, `select()` for granular rebuilds).
- **Dependency Injection**: Centralized in `lib/presentation/providers/di_providers.dart` and overridden inside `ProviderScope` in `lib/main.dart`.
- **Persistence**: ObjectBox 5.3.2 (additive schema evolution keeping UIDs intact).

---

## Development Setup

Requirements: **Flutter 3.50.1** (Dart 3.14.0), Android SDK with `compileSdk = 37` / JDK 17+.

```bash
# Install dependencies
flutter pub get

# Regenerate ObjectBox bindings (after modifying @Entity models)
dart run build_runner build

# Static analysis
flutter analyze --no-fatal-infos

# Run unit, provider, and widget tests
flutter test --reporter expanded

# Build Android debug APK
flutter build apk --debug
```

---

## Testing

Tests live under `test/` mirroring `lib/` and use `mocktail` with shared mocks in `test/helpers/mock_repositories.dart`.

```bash
# Full test suite
flutter test --reporter expanded

# Integration test on a connected device/emulator
flutter test integration_test/app_test.dart -d <device-id>
```
