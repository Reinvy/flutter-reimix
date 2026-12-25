import 'dart:convert';
import 'dart:io';

import '../../core/utils/title_sanitizer.dart';
import '../../domain/entities/lyrics.dart';
import '../../domain/repositories/lyrics_repository.dart';
import '../../objectbox.g.dart';
import '../datasources/local/objectbox_datasource.dart';
import '../models/lyrics_model.dart';

/// LRC timestamp format: [mm:ss.xx] or [mm:ss.xxx]
final _lrcLineRegex = RegExp(r'^\[(\d{2}):(\d{2})\.(\d{2,3})\](.*)$');

/// Parses a raw LRC string into a list of [LyricLine] objects.
List<LyricLine> parseLrc(String lrc) {
  final lines = <LyricLine>[];
  for (final raw in lrc.split('\n')) {
    final match = _lrcLineRegex.firstMatch(raw.trim());
    if (match == null) continue;
    final minutes = int.parse(match.group(1)!);
    final seconds = int.parse(match.group(2)!);
    final centis = match.group(3)!;
    final ms = int.parse(centis.padRight(3, '0').substring(0, 3));
    final text = match.group(4)!.trim();
    lines.add(
      LyricLine(
        timestamp: Duration(minutes: minutes, seconds: seconds, milliseconds: ms),
        text: text,
      ),
    );
  }
  lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
  return lines;
}

Lyrics _toEntity(LyricsModel m, {LyricsSource source = LyricsSource.cache}) {
  return Lyrics(
    songId: m.songId,
    plainText: m.plainText,
    syncedLines: m.syncedLrc != null ? parseLrc(m.syncedLrc!) : null,
    fetchedAt: m.fetchedAt,
    source: source,
  );
}

class LyricsRepositoryImpl implements LyricsRepository {
  final ObjectBoxDatasource _db;

  static const _getUrl = 'https://lrclib.net/api/get';
  static const _searchUrl = 'https://lrclib.net/api/search';

  LyricsRepositoryImpl(this._db);

  @override
  Future<Lyrics?> getCachedLyrics(int songId) async {
    final query = _db.lyricsBox.query(LyricsModel_.songId.equals(songId)).build();
    final existing = query.findFirst();
    query.close();
    if (existing == null) return null;
    return _toEntity(existing, source: LyricsSource.cache);
  }

  @override
  Future<Lyrics?> loadLocalLrcFile(int songId, String audioFilePath) async {
    if (audioFilePath.startsWith('youtube://') || audioFilePath.startsWith('http')) {
      return null;
    }
    try {
      final dotIdx = audioFilePath.lastIndexOf('.');
      final lrcPath = dotIdx > 0 ? '${audioFilePath.substring(0, dotIdx)}.lrc' : '$audioFilePath.lrc';
      final file = File(lrcPath);
      if (!await file.exists()) return null;

      final content = await file.readAsString();
      final parsed = parseLrc(content);
      if (parsed.isEmpty && content.trim().isEmpty) return null;

      final lyrics = Lyrics(
        songId: songId,
        plainText: parsed.isEmpty ? content.trim() : null,
        syncedLines: parsed.isNotEmpty ? parsed : null,
        fetchedAt: DateTime.now(),
        source: LyricsSource.lrcFile,
      );
      await cacheLyrics(lyrics);
      return lyrics;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Lyrics?> fetchLyrics({
    required int songId,
    required String title,
    required String artist,
    int? durationSeconds,
  }) async {
    final sanitized = TitleSanitizer.sanitize(title, channelName: artist.isNotEmpty ? artist : null);
    final queryTitle = sanitized.title.isNotEmpty ? sanitized.title : title;
    final queryArtist = sanitized.artist != 'Unknown Artist' ? sanitized.artist : artist;

    // 1. Try exact match /api/get
    final exact = await _fetchExact(
      songId: songId,
      title: queryTitle,
      artist: queryArtist,
      durationSeconds: durationSeconds,
    );
    if (exact != null) {
      await cacheLyrics(exact);
      return exact;
    }

    // 2. Fallback to /api/search picking closest duration match
    final searched = await _fetchSearchFallback(
      songId: songId,
      title: queryTitle,
      artist: queryArtist,
      durationSeconds: durationSeconds,
    );
    if (searched != null) {
      await cacheLyrics(searched);
      return searched;
    }

    return null;
  }

  Future<Lyrics?> _fetchExact({
    required int songId,
    required String title,
    required String artist,
    int? durationSeconds,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final params = <String, String>{
        'track_name': title,
        'artist_name': artist,
        if (durationSeconds != null) 'duration': '$durationSeconds',
      };
      final uri = Uri.parse(_getUrl).replace(queryParameters: params);
      final request = await client.getUrl(uri);
      request.headers.set('User-Agent', 'Reimix/2.0 (music player)');
      final response = await request.close();
      if (response.statusCode != 200) return null;

      final body = await response.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      return _jsonToLyrics(songId, json, LyricsSource.lrclib);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<Lyrics?> _fetchSearchFallback({
    required int songId,
    required String title,
    required String artist,
    int? durationSeconds,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final q = [artist, title].where((e) => e.trim().isNotEmpty).join(' ').trim();
      final uri = Uri.parse(_searchUrl).replace(queryParameters: {'q': q});
      final request = await client.getUrl(uri);
      request.headers.set('User-Agent', 'Reimix/2.0 (music player)');
      final response = await request.close();
      if (response.statusCode != 200) return null;

      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! List || decoded.isEmpty) return null;

      Map<String, dynamic>? best;
      double bestScore = double.infinity;
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final hasAny = item['syncedLyrics'] != null || item['plainLyrics'] != null;
        if (!hasAny) continue;
        final itemDur = (item['duration'] as num?)?.toDouble();
        double score = item['syncedLyrics'] != null ? 0 : 100;
        if (durationSeconds != null && itemDur != null) {
          score += (itemDur - durationSeconds).abs();
        }
        if (score < bestScore) {
          bestScore = score;
          best = item;
        }
      }
      if (best == null) return null;
      return _jsonToLyrics(songId, best, LyricsSource.lrclib);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Lyrics? _jsonToLyrics(int songId, Map<String, dynamic> json, LyricsSource source) {
    final syncedLrc = json['syncedLyrics'] as String?;
    final plainText = json['plainLyrics'] as String?;
    if ((syncedLrc == null || syncedLrc.trim().isEmpty) &&
        (plainText == null || plainText.trim().isEmpty)) {
      return null;
    }
    return Lyrics(
      songId: songId,
      plainText: plainText,
      syncedLines: syncedLrc != null && syncedLrc.trim().isNotEmpty ? parseLrc(syncedLrc) : null,
      fetchedAt: DateTime.now(),
      source: source,
    );
  }

  @override
  Future<void> cacheLyrics(Lyrics lyrics) async {
    final query = _db.lyricsBox.query(LyricsModel_.songId.equals(lyrics.songId)).build();
    final existing = query.findFirst();
    query.close();
    if (existing != null) {
      _db.lyricsBox.remove(existing.id);
    }

    final model = LyricsModel()
      ..songId = lyrics.songId
      ..plainText = lyrics.plainText
      ..syncedLrc = lyrics.syncedLines != null ? _lyricLinesToLrc(lyrics.syncedLines!) : null
      ..fetchedAt = lyrics.fetchedAt;
    _db.lyricsBox.put(model);
  }

  @override
  Future<Lyrics> saveCustomLyrics(int songId, String rawText) async {
    final trimmed = rawText.trim();
    final parsed = parseLrc(trimmed);
    final lyrics = Lyrics(
      songId: songId,
      plainText: parsed.isEmpty ? trimmed : null,
      syncedLines: parsed.isNotEmpty ? parsed : null,
      fetchedAt: DateTime.now(),
      source: LyricsSource.custom,
    );
    await cacheLyrics(lyrics);
    return lyrics;
  }

  @override
  Future<void> clearCache() async {
    _db.lyricsBox.removeAll();
  }

  String _lyricLinesToLrc(List<LyricLine> lines) {
    return lines
        .map((l) {
          final m = l.timestamp.inMinutes.toString().padLeft(2, '0');
          final s = (l.timestamp.inSeconds % 60).toString().padLeft(2, '0');
          final ms = (l.timestamp.inMilliseconds % 1000).toString().padLeft(3, '0');
          return '[$m:$s.$ms]${l.text}';
        })
        .join('\n');
  }
}
