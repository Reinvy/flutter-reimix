import 'package:flutter/material.dart';

import '../theme/mood_theme.dart';

/// Strongly typed multi-language localization supporting English (`en`) and
/// Bahasa Indonesia (`id`). Access anywhere via `context.l10n`.
class AppLocalizations {
  final Locale locale;

  const AppLocalizations(this.locale);

  bool get isIndonesian => locale.languageCode == 'id';

  static const List<Locale> supportedLocales = [Locale('en'), Locale('id')];

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  String _t(String en, String id) => isIndonesian ? id : en;

  // ── App & Navigation ────────────────────────────────────────────────────────
  String get appName => 'Reimix';
  String get appTagline => _t('Your mood. Your music.', 'Mood kamu. Musik kamu.');
  String get navHome => _t('Home', 'Beranda');
  String get navLibrary => _t('Library', 'Pustaka');
  String get navPlaylists => _t('Playlists', 'Playlist');
  String get navOnline => _t('Online', 'Online');
  String get navSearch => _t('Search', 'Cari');

  // ── Common Actions ──────────────────────────────────────────────────────────
  String get cancel => _t('Cancel', 'Batal');
  String get confirm => _t('Confirm', 'Konfirmasi');
  String get save => _t('Save', 'Simpan');
  String get create => _t('Create', 'Buat');
  String get delete => _t('Delete', 'Hapus');
  String get rename => _t('Rename', 'Ubah Nama');
  String get edit => _t('Edit', 'Ubah');
  String get close => _t('Close', 'Tutup');
  String get done => _t('Done', 'Selesai');
  String get retry => _t('Retry', 'Coba Lagi');
  String get reset => _t('Reset', 'Atur Ulang');
  String get clear => _t('Clear', 'Bersihkan');
  String get clearAll => _t('Clear all', 'Hapus semua');
  String get seeAll => _t('See All', 'Lihat Semua');
  String get showLess => _t('Show Less', 'Tutup');
  String get add => _t('Add', 'Tambah');
  String get remove => _t('Remove', 'Hapus');
  String get share => _t('Share', 'Bagikan');
  String get copyAll => _t('Copy All', 'Salin Semua');
  String get copied => _t('Copied to clipboard', 'Disalin ke papan klip');
  String get openSettings => _t('Open Settings', 'Buka Pengaturan');
  String get unknownArtist => _t('Unknown Artist', 'Artis Tidak Dikenal');
  String get unknownAlbum => _t('Unknown Album', 'Album Tidak Dikenal');
  String get unknownSong => _t('Unknown Song', 'Lagu Tidak Dikenal');
  String get playAll => _t('Play All', 'Putar Semua');
  String get shuffle => _t('Shuffle', 'Acak');
  String get play => _t('Play', 'Putar');
  String get pause => _t('Pause', 'Jeda');
  String get resume => _t('Resume', 'Lanjutkan');
  String get searchHint => _t('Songs, artists, albums…', 'Lagu, artis, album…');
  String get filterHint => _t('Filter songs…', 'Filter lagu…');
  String get ok => _t('OK', 'OK');
  String get skip => _t('Skip', 'Lewati');
  String get selected => _t('selected', 'dipilih');

  String songsCount(int count) =>
      isIndonesian ? '$count lagu' : '$count ${count == 1 ? 'song' : 'songs'}';

  String daysCount(int count) =>
      isIndonesian ? '$count hari' : '$count ${count == 1 ? 'day' : 'days'}';

  // ── Onboarding / Permissions ────────────────────────────────────────────────
  String get permissionTitle => _t("Let's find your music", 'Mari temukan musikmu');
  String get permissionSubtext => _t(
    'Allow local audio access to scan songs on your device, or skip straight to online streaming.',
    'Izinkan akses audio lokal untuk memindai lagu di perangkat, atau lewati langsung ke streaming online.',
  );
  String get permissionHighlightLocal => _t(
    'Offline library with album art & tags',
    'Pustaka offline lengkap dengan sampul & tag',
  );
  String get permissionHighlightMood => _t(
    'Dynamic themes & smart mood mixes',
    'Tema dinamis & mix mood otomatis',
  );
  String get permissionHighlightStudio => _t(
    'Equalizer, synced lyrics & focus sanctuary',
    'Equalizer, lirik tersinkronisasi & ruang fokus',
  );
  String get grantAccess => _t('Grant Access', 'Berikan Akses');
  String get skipBrowseOnline => _t('Skip & Browse Online', 'Lewati & Jelajahi Online');
  String get permissionDeniedTitle => _t('Permissions Required', 'Izin Diperlukan');
  String get permissionDeniedBody => _t(
    'Storage or audio access is permanently denied. Enable it in Settings to scan local songs, or continue with Online mode.',
    'Akses penyimpanan/audio ditolak permanen. Aktifkan di Pengaturan untuk memindai lagu lokal, atau lanjutkan dengan mode Online.',
  );
  String get permissionRetryTitle => _t('Access Not Granted', 'Akses Belum Diberikan');
  String get permissionRetryBody => _t(
    'Audio access is needed to scan music files on your device.',
    'Akses audio diperlukan untuk memindai file musik di perangkat Anda.',
  );
  String get notifOptionalBanner => _t(
    'Notifications are disabled — timer will still pause music automatically.',
    'Notifikasi nonaktif — timer tetap menjeda musik secara otomatis.',
  );

  // ── Greetings & Moods ───────────────────────────────────────────────────────
  String get goodMorning => _t('Good morning', 'Selamat pagi');
  String get goodAfternoon => _t('Good afternoon', 'Selamat siang');
  String get goodEvening => _t('Good evening', 'Selamat malam');
  String get homeSubtitle => _t('What are you feeling today?', 'Apa suasana hatimu hari ini?');
  String get chooseYourMood => _t('Mood Studio', 'Studio Mood');

  String moodName(MoodType mood) => switch (mood) {
    MoodType.calm => _t('Calm', 'Tenang'),
    MoodType.sad => _t('Sad', 'Sendu'),
    MoodType.energetic => _t('Energetic', 'Bersemangat'),
    MoodType.night => _t('Night', 'Malam'),
    MoodType.focus => _t('Focus', 'Fokus'),
  };

  String moodSubtitle(MoodType mood) => switch (mood) {
    MoodType.calm => _t('Soft & relaxing', 'Lembut & santai'),
    MoodType.sad => _t('Melancholic rain', 'Sendu & syahdu'),
    MoodType.energetic => _t('High energy', 'Penuh energi'),
    MoodType.night => _t('Late night glow', 'Nuansa malam'),
    MoodType.focus => _t('Deep flow', 'Konsentrasi penuh'),
  };

  String moodMixTitle(MoodType mood) =>
      isIndonesian ? 'Mix ${moodName(mood)}' : '${moodName(mood)} Mix';

  // ── Home ────────────────────────────────────────────────────────────────────
  String get nowPlayingBadge => _t('NOW PLAYING', 'SEDANG DIPUTAR');
  String get quickShuffle => _t('Quick Shuffle', 'Acak Cepat');
  String get quickShuffleSub => _t('Shuffle your library', 'Acak seluruh pustaka');
  String get quickPicks => _t('Quick Picks', 'Pilihan Cepat');
  String get jumpBackIn => _t('Jump Back In', 'Putar Kembali');
  String get recentlyPlayed => _t('Recently Played', 'Baru Diputar');
  String get yourFavorites => _t('Your Favorites', 'Favorit Kamu');
  String get yourPlaylists => _t('Your Playlists', 'Playlist Kamu');
  String get addedThisWeek => _t('Added This Week', 'Ditambahkan Minggu Ini');
  String get rediscover => _t('Rediscover', 'Temukan Kembali');
  String get noSongsPlayedYet => _t(
    'No songs played yet — tap a track to begin',
    'Belum ada lagu diputar — ketuk lagu untuk mulai',
  );
  String get noFavorites => _t(
    'No favorites yet — heart a song you love',
    'Belum ada favorit — tandai hati lagu kesukaanmu',
  );

  // ── Library ─────────────────────────────────────────────────────────────────
  String get library => _t('Library', 'Pustaka');
  String get librarySubtitle => _t(
    'All your local & downloaded music',
    'Semua musik lokal & unduhanmu',
  );
  String get songs => _t('Songs', 'Lagu');
  String get albums => _t('Albums', 'Album');
  String get artists => _t('Artists', 'Artis');
  String get folders => _t('Folders', 'Folder');
  String get noMusicFound => _t(
    'No music found. Make sure audio files are on your device.',
    'Tidak ada musik ditemukan. Pastikan file audio ada di perangkat Anda.',
  );
  String get scanNow => _t('Scan Now', 'Pindai Sekarang');
  String get libraryScanned => _t('Library scanned!', 'Pustaka selesai dipindai!');
  String get libraryRebuilt => _t(
    'Library rebuilt — please rescan your music.',
    'Pustaka dibangun ulang — silakan pindai ulang musik Anda.',
  );
  String get storagePermissionBanner => _t(
    'Storage access required. Tap Settings to grant.',
    'Akses penyimpanan diperlukan. Ketuk Pengaturan untuk mengizinkan.',
  );
  String get sort => _t('Sort', 'Urutkan');
  String get sortBy => _t('Sort Songs By', 'Urutkan Lagu Berdasarkan');
  String get sortTitle => _t('Title', 'Judul');
  String get sortArtist => _t('Artist', 'Artis');
  String get sortAlbum => _t('Album', 'Album');
  String get sortDateAdded => _t('Date Added', 'Tanggal Ditambahkan');
  String get sortDuration => _t('Duration', 'Durasi');
  String get ascending => _t('Ascending', 'Naik');
  String get descending => _t('Descending', 'Turun');
  String get multiSelect => _t('Select', 'Pilih');

  // ── Song Context Menu & Metadata Editor ─────────────────────────────────────
  String get playNext => _t('Play Next', 'Putar Berikutnya');
  String get addedToPlayNext => _t('Added to play next', 'Ditambahkan untuk diputar berikutnya');
  String get addToQueue => _t('Add to Queue', 'Tambah ke Antrean');
  String get addedToQueue => _t('Added to queue', 'Ditambahkan ke antrean');
  String get addToPlaylist => _t('Add to Playlist', 'Tambah ke Playlist');
  String get addedToPlaylist => _t('Added to playlist', 'Ditambahkan ke playlist');
  String get addToFavorites => _t('Add to Favorites', 'Tambah ke Favorit');
  String get removeFromFavorites => _t('Remove from Favorites', 'Hapus dari Favorit');
  String get removeFromPlaylist => _t('Remove from Playlist', 'Hapus dari Playlist');
  String get moodTags => _t('Mood Tags', 'Tag Mood');
  String get moodTagsUpdated => _t('Mood tags updated', 'Tag mood diperbarui');
  String get moodTagsHint => _t(
    'Tag this song with moods to include it in automatic Mood Mixes.',
    'Beri tag mood agar lagu masuk ke Mix Mood otomatis.',
  );
  String get songInfo => _t('Song Info', 'Info Lagu');
  String get editTags => _t('Edit Tags', 'Edit Tag');
  String get tagsSaved => _t('Tags saved', 'Tag berhasil disimpan');
  String get goToAlbum => _t('Go to Album', 'Buka Album');
  String get goToArtist => _t('Go to Artist', 'Buka Artis');
  String get fieldTitle => _t('Title', 'Judul');
  String get fieldArtist => _t('Artist', 'Artis');
  String get fieldAlbum => _t('Album', 'Album');
  String get fieldGenre => _t('Genre', 'Genre');
  String get fieldYear => _t('Year', 'Tahun');
  String get fieldDuration => _t('Duration', 'Durasi');
  String get fieldPlays => _t('Plays', 'Putaran');
  String get fieldListened => _t('Total Listened', 'Total Didengar');
  String get fieldPath => _t('Source / Path', 'Sumber / Lokasi');

  // ── Now Playing, Vinyl, Waveform, A-B Loop, Visualizer ──────────────────────
  String get nowPlaying => _t('Now Playing', 'Sedang Diputar');
  String get nothingPlaying => _t('Nothing playing yet', 'Belum ada lagu diputar');
  String get coverTab => _t('Cover', 'Sampul');
  String get vinylMode => _t('Vinyl', 'Vinyl');
  String get lyrics => _t('Lyrics', 'Lirik');
  String get visualizer => _t('Visualizer', 'Visualizer');
  String get visualizerWaves => _t('Waves', 'Gelombang');
  String get visualizerAura => _t('Aura', 'Aura');
  String get visualizerSpectrum => _t('Spectrum', 'Spektrum');
  String get queue => _t('Queue', 'Antrean');
  String get queueEmpty => _t('Your queue is empty', 'Antrean kosong');
  String get clearQueue => _t('Clear Queue', 'Kosongkan Antrean');
  String get saveQueueAsPlaylist => _t('Save as Playlist', 'Simpan ke Playlist');
  String get abLoop => _t('A-B Loop', 'Loop A-B');
  String get setPointA => _t('Set A', 'Tandai A');
  String get setPointB => _t('Set B', 'Tandai B');
  String get clearLoop => _t('Clear Loop', 'Hapus Loop');
  String get speed => _t('Speed', 'Kecepatan');
  String get pitch => _t('Pitch', 'Nada');
  String get cached => _t('Cached', 'Cache');
  String get streaming => _t('Streaming…', 'Streaming…');
  String get localAudio => _t('Local Audio', 'Audio Lokal');
  String get removedFromQueue => _t('Removed from queue', 'Dihapus dari antrean');

  // ── Lyrics v2 ───────────────────────────────────────────────────────────────
  String get noLyrics => _t('No lyrics found', 'Lirik tidak ditemukan');
  String get loadLyrics => _t('Load Lyrics', 'Muat Lirik');
  String get editLyrics => _t('Edit Lyrics', 'Edit Lirik');
  String get pasteLyricsHint => _t(
    'Paste plain or timestamped LRC lyrics ([00:12.00] Line)…',
    'Tempel lirik biasa atau format LRC ([00:12.00] Baris)…',
  );
  String get lyricsSaved => _t('Custom lyrics saved', 'Lirik kustom tersimpan');
  String get tapLineToSeek => _t('Tap any line to seek', 'Ketuk baris untuk lompat');
  String get shareQuote => _t('Share Quote', 'Bagikan Kutipan');
  String get lyricsSourceCache => _t('Cached', 'Tersimpan');
  String get lyricsSourceLrc => _t('Local LRC', 'LRC Lokal');
  String get lyricsSourceLrclib => _t('LRCLIB', 'LRCLIB');
  String get lyricsSourceCustom => _t('Custom', 'Kustom');
  String get lyricsSourcePlain => _t('Plain', 'Teks');

  // ── Equalizer Studio ────────────────────────────────────────────────────────
  String get equalizer => _t('Equalizer', 'Equalizer');
  String get equalizerSubtitle => _t(
    'Sculpt frequencies & boost loudness',
    'Atur frekuensi & tingkatkan kejernihan suara',
  );
  String get enableEqualizer => _t('Enable Equalizer', 'Aktifkan Equalizer');
  String get loudnessBooster => _t('Loudness Booster', 'Penguat Volume');
  String get eqUnsupported => _t(
    'Hardware audio equalizer is available on Android devices.',
    'Equalizer audio perangkat keras tersedia pada perangkat Android.',
  );
  String eqPresetLabel(String preset) => switch (preset) {
    'flat' => _t('Flat', 'Datar'),
    'bassBoost' => _t('Bass+', 'Bass+'),
    'pop' => 'Pop',
    'rock' => 'Rock',
    'vocal' => _t('Vocal', 'Vokal'),
    'acoustic' => _t('Acoustic', 'Akustik'),
    'lofiNight' => _t('Lo-Fi', 'Lo-Fi'),
    'custom' => _t('Custom', 'Kustom'),
    _ => preset,
  };

  // ── Focus Sanctuary (Sleep + Pomodoro + Breathing) ──────────────────────────
  String get focusMode => _t('Focus Sanctuary', 'Ruang Fokus');
  String get sleepTimer => _t('Sleep Timer', 'Timer Tidur');
  String get sleepTimerEnded => _t('Sleep timer ended', 'Timer tidur selesai');
  String get endOfSong => _t('End of Song', 'Akhir Lagu');
  String get editTimer => _t('Edit Timer', 'Ubah Timer');
  String get cancelTimer => _t('Cancel Timer', 'Batalkan Timer');
  String get setCustom => _t('Set Custom', 'Atur Kustom');
  String get custom => _t('Custom', 'Kustom');
  String get minutes => _t('min', 'mnt');
  String get left => _t('left', 'tersisa');
  String get pomodoro => _t('Pomodoro', 'Pomodoro');
  String get focusPhase => _t('Focus', 'Fokus');
  String get breakPhase => _t('Break', 'Istirahat');
  String get sessionsDone => _t('Sessions completed', 'Sesi selesai');
  String get pomodoroFocusEnded => _t(
    'Focus session complete! Time for a short break.',
    'Sesi fokus selesai! Saatnya istirahat sejenak.',
  );
  String get pomodoroBreakEnded => _t(
    'Break is over! Ready for your next focus session.',
    'Istirahat selesai! Siap untuk sesi fokus berikutnya.',
  );
  String get breathing => _t('Breathe', 'Napas');
  String get inhale => _t('Inhale', 'Tarik Napas');
  String get holdBreath => _t('Hold', 'Tahan');
  String get exhale => _t('Exhale', 'Hembuskan');
  String get boxBreathing => _t('Box 4-4-4-4', 'Kotak 4-4-4-4');
  String get relax478 => _t('Relax 4-7-8', 'Rileks 4-7-8');
  String get tapForControls => _t('Tap screen for controls', 'Ketuk layar untuk kontrol');

  // ── Playlists & M3U ─────────────────────────────────────────────────────────
  String get playlists => _t('Playlists', 'Playlist');
  String get smartMixes => _t('Smart Mixes', 'Mix Pintar');
  String get myPlaylists => _t('My Playlists', 'Playlist Saya');
  String get newPlaylist => _t('New Playlist', 'Playlist Baru');
  String get createPlaylist => _t('Create Playlist', 'Buat Playlist');
  String get playlistNameHint => _t('Playlist name', 'Nama playlist');
  String get addCover => _t('Add Cover', 'Tambah Sampul');
  String get editCover => _t('Edit Cover', 'Ubah Sampul');
  String get noPlaylistsYet => _t(
    'No playlists yet.\nTap + to create your first one.',
    'Belum ada playlist.\nKetuk + untuk membuat yang pertama.',
  );
  String get mostPlayed => _t('Most Played', 'Paling Sering Diputar');
  String get neverPlayed => _t('Never Played', 'Belum Pernah Diputar');
  String get playlistNotFound => _t('Playlist not found.', 'Playlist tidak ditemukan.');
  String get addSongs => _t('Add Songs', 'Tambah Lagu');
  String get exportM3u => _t('Export M3U', 'Ekspor M3U');
  String get importM3u => _t('Import M3U', 'Impor M3U');
  String get pasteM3uHint => _t(
    'Paste #EXTM3U content or file paths (one per line)…',
    'Tempel isi #EXTM3U atau path file (satu per baris)…',
  );
  String get deletePlaylistTitle => _t('Delete Playlist', 'Hapus Playlist');
  String deletePlaylistBody(String name) => _t(
    'Delete "$name"? This cannot be undone.',
    'Hapus "$name"? Tindakan ini tidak dapat dibatalkan.',
  );
  String get emptyPlaylistSongs => _t(
    'No songs yet. Tap Add Songs to build this playlist.',
    'Belum ada lagu. Ketuk Tambah Lagu untuk mengisi playlist ini.',
  );
  String get nameEmptyError => _t('Name cannot be empty.', 'Nama tidak boleh kosong.');
  String get nameTooLongError => _t(
    'Name must be 60 characters or fewer.',
    'Nama maksimal 60 karakter.',
  );
  String importedSongsCount(int matched) => _t(
    'Imported $matched matching songs.',
    'Mengimpor $matched lagu yang cocok.',
  );

  // ── Search ──────────────────────────────────────────────────────────────────
  String get searchMusicPrompt => _t('Search your music library', 'Cari di pustaka musikmu');
  String get recentSearches => _t('Recent Searches', 'Pencarian Terakhir');
  String get allCategory => _t('All', 'Semua');
  String noResultsFor(String query) => _t(
    'No results for "$query"',
    'Tidak ada hasil untuk "$query"',
  );
  String get tryDifferentKeyword => _t(
    'Try a different keyword.',
    'Coba kata kunci lain.',
  );

  // ── Online Hub & Download Manager ───────────────────────────────────────────
  String get onlineSearchHint => _t('Search YouTube Music…', 'Cari YouTube Music…');
  String get exploreMoodsOnline => _t('Explore Mood Radios', 'Jelajahi Radio Mood');
  String get trendingMusic => _t('Trending Now', 'Sedang Tren');
  String get onlineEmptyHint => _t(
    'Search to stream & download tracks for offline listening.',
    'Cari untuk streaming & unduh lagu agar bisa didengar offline.',
  );
  String get onlineLoadError => _t(
    'Could not load online streams. Check your connection.',
    'Gagal memuat stream online. Periksa koneksi Anda.',
  );
  String get downloadManager => _t('Downloads', 'Unduhan');
  String get noActiveDownloads => _t('No active downloads.', 'Tidak ada unduhan aktif.');
  String get queued => _t('Queued', 'Antre');
  String get downloaded => _t('Downloaded', 'Terunduh');
  String get downloadComplete => _t('Download Complete', 'Unduhan Selesai');
  String get downloadFailed => _t('Download failed', 'Unduhan gagal');
  String get downloadQueued => _t('Queued for download', 'Masuk antrean unduhan');
  String get alreadyDownloadedOrQueued => _t(
    'Already downloading or queued.',
    'Sudah sedang diunduh atau dalam antrean.',
  );
  String get playPlaylistQueue => _t('Play Playlist', 'Putar Playlist');
  String get liveBadge => 'LIVE';
  String get moreOptions => _t('More options', 'Opsi lainnya');

  // ── Stats / Listening Insights ──────────────────────────────────────────────
  String get stats => _t('Listening Insights', 'Statistik Mendengar');
  String get timeframe7d => _t('7 Days', '7 Hari');
  String get timeframe30d => _t('30 Days', '30 Hari');
  String get timeframeAll => _t('All Time', 'Semua Waktu');
  String get totalTime => _t('Total Time', 'Total Waktu');
  String get streak => _t('Streak', 'Beruntun');
  String get totalPlays => _t('Total Plays', 'Total Putar');
  String get peakHour => _t('Peak Hour', 'Jam Favorit');
  String get last7Days => _t('Last 7 Days', '7 Hari Terakhir');
  String get timeOfDay => _t('Listening Rhythm', 'Ritme Mendengar');
  String get morning => _t('Morning', 'Pagi');
  String get afternoon => _t('Afternoon', 'Siang');
  String get evening => _t('Evening', 'Sore');
  String get night => _t('Night', 'Malam');
  String get topSongs => _t('Top Songs', 'Lagu Teratas');
  String get topArtists => _t('Top Artists', 'Artis Teratas');
  String get recentHistory => _t('Recent History', 'Riwayat Terbaru');
  String get today => _t('Today', 'Hari Ini');
  String get yesterday => _t('Yesterday', 'Kemarin');
  String get earlier => _t('Earlier', 'Sebelumnya');
  String playsCount(int count) => isIndonesian ? '$count putar' : '$count plays';
  String get noStatsYet => _t(
    'Play a few songs to unlock your listening insights!',
    'Putar beberapa lagu untuk melihat statistik mendengarmu!',
  );

  // ── Settings Studio ─────────────────────────────────────────────────────────
  String get settings => _t('Settings', 'Pengaturan');
  String get sectionAppearance => _t('Appearance', 'Tampilan');
  String get sectionAudio => _t('Audio & Playback', 'Audio & Pemutaran');
  String get sectionOnline => _t('Online & Storage', 'Online & Penyimpanan');
  String get sectionLibrary => _t('Library & Scanning', 'Pustaka & Pemindaian');
  String get sectionBackup => _t('Backup & Restore', 'Cadangkan & Pulihkan');
  String get sectionAbout => _t('Insights & About', 'Statistik & Tentang');
  String get theme => _t('Theme', 'Tema');
  String get themeLight => _t('Light', 'Terang');
  String get themeSystem => _t('System', 'Sistem');
  String get themeDark => _t('Dark', 'Gelap');
  String get language => _t('Language', 'Bahasa');
  String get langSystem => _t('System', 'Sistem');
  String get langEnglish => 'English';
  String get langIndonesian => 'Indonesia';
  String get defaultMood => _t('Default Mood', 'Mood Bawaan');
  String get moodOverlayToggle => _t('Mood Ambient Effects', 'Efek Partikel Mood');
  String get moodOverlaySub => _t(
    'Show falling petals, rain, stars, and aura ripples',
    'Tampilkan kelopak sakura, hujan, bintang, dan riak energi',
  );
  String get vinylModeDefault => _t('Vinyl Disc Mode', 'Mode Piringan Vinyl');
  String get vinylModeSub => _t(
    'Spin a vinyl record on Now Playing by default',
    'Putar piringan hitam di layar Sedang Diputar',
  );
  String get audioFocusBehavior => _t('Audio Focus Pause', 'Jeda Fokus Audio');
  String get audioFocusSub => _t(
    'Pause playback when other apps take audio focus',
    'Jeda musik saat aplikasi lain memutar suara',
  );
  String get restoreSession => _t('Restore Last Session', 'Pulihkan Sesi Terakhir');
  String get restoreSessionSub => _t(
    'Remember last queue & track position on restart',
    'Ingat antrean & posisi terakhir saat dibuka ulang',
  );
  String get streamingQuality => _t('Streaming Quality', 'Kualitas Streaming');
  String get streamingQualitySub => _t(
    'Select preferred YouTube audio bitrate',
    'Pilih kualitas bitrate audio streaming',
  );
  String get qualityAuto => _t('Auto', 'Otomatis');
  String get qualityLow => _t('Low', 'Rendah');
  String get qualityMedium => _t('Medium', 'Sedang');
  String get qualityHigh => _t('High', 'Tinggi');
  String get maxDiskCache => _t('Max Disk Cache', 'Maksimum Cache Disk');
  String get maxDiskCacheSub => _t(
    'Oldest cached streams auto-evict when limit is reached',
    'Stream lama dihapus otomatis (LRU) saat batas tercapai',
  );
  String get clearAudioCache => _t('Clear Audio Cache', 'Hapus Cache Audio');
  String get clearLyricsCache => _t('Clear Lyrics Cache', 'Hapus Cache Lirik');
  String get cacheCleared => _t('Cache cleared', 'Cache berhasil dibersihkan');
  String get lyricsCacheCleared => _t('Lyrics cache cleared', 'Cache lirik dibersihkan');
  String get minDuration => _t('Minimum Song Duration', 'Durasi Minimum Lagu');
  String minDurationSub(int seconds) => _t(
    'Ignore audio shorter than ${seconds}s (ringtones/alerts)',
    'Abaikan audio di bawah ${seconds}d (nada dering/notifikasi)',
  );
  String get excludedFolders => _t('Excluded Folders', 'Folder Dikecualikan');
  String get noExcludedFolders => _t(
    'No folders excluded. Scans all directories.',
    'Tidak ada folder dikecualikan. Memindai semua direktori.',
  );
  String get excludeFolderHint => _t(
    'Enter a folder path snippet to exclude (e.g. /WhatsApp Audio/):',
    'Masukkan potongan path folder yang dikecualikan (contoh /WhatsApp Audio/):',
  );
  String get rescanLibrary => _t('Rescan Library Now', 'Pindai Ulang Pustaka');
  String get exportBackup => _t('Export Backup (JSON)', 'Ekspor Cadangan (JSON)');
  String get restoreBackup => _t('Restore Backup (JSON)', 'Pulihkan Cadangan (JSON)');
  String get restoreBackupHint => _t(
    'Paste previously exported Reimix JSON backup…',
    'Tempel teks cadangan JSON Reimix sebelumnya…',
  );
  String get backupRestored => _t('Backup restored successfully!', 'Cadangan berhasil dipulihkan!');
  String get backupInvalid => _t('Invalid backup JSON.', 'Format cadangan JSON tidak valid.');
  String get errorLog => _t('Error Log', 'Log Error');
  String get errorLogSub => _t('View recent playback errors', 'Lihat error pemutaran terbaru');
  String get noErrorsLogged => _t('No errors logged.', 'Tidak ada error tercatat.');
  String get noErrorsSub => _t(
    'Everything is running smoothly.',
    'Semua berjalan dengan lancar.',
  );
  String get clearLogs => _t('Clear Logs', 'Hapus Log');

  // ── Playback Error Messages ─────────────────────────────────────────────────
  String get audioErrorSkip => _t(
    'Playback failed — skipping to next track.',
    'Gagal memutar — lanjut ke lagu berikutnya.',
  );
  String get audioErrorNetwork => _t(
    'Could not load online stream. Check your connection.',
    'Gagal memuat stream online. Periksa koneksi internet Anda.',
  );
  String get audioErrorMissing => _t(
    'Audio file not found — skipping track.',
    'File audio tidak ditemukan — melewati lagu.',
  );
  String get audioErrorStreamUnavailable => _t(
    'This online track is unavailable right now.',
    'Lagu online ini sedang tidak tersedia.',
  );
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'id'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
