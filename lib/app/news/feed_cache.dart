import 'dart:convert';
import 'dart:developer' as developer;

import 'package:just_storage/just_storage.dart';
import 'package:news_online/app/news/article.dart';

/// A feed as it was last fetched.
final class CachedFeed {
  const CachedFeed({required this.fetched, required this.articles});

  final DateTime fetched;
  final List<Article> articles;
}

/// The last stories of each feed, kept so the app has something to show
/// without a connection.
///
/// Only headlines, summaries and pictures are kept, at most [perFeed]
/// stories of at most [maxFeeds] feeds: web storage is small. Saved
/// articles keep their full text elsewhere.
final class FeedCache {
  FeedCache({required this._storage, this.maxFeeds = 40, this.perFeed = 25});

  static const indexKey = 'feedCache.index';
  static const _prefix = 'feedCache:';

  final JustKeyValueStorage _storage;
  final int maxFeeds;
  final int perFeed;

  /// Feed address → when it was fetched, in milliseconds since the epoch.
  Map<String, int>? _index;

  /// The feed at [url] as last fetched, if kept.
  Future<CachedFeed?> read(String url) async {
    try {
      final text = await _storage.read('$_prefix$url');
      if (text == null) return null;
      final json = jsonDecode(text) as Map<String, Object?>;
      final articles = json['articles'] as List<Object?>;
      return CachedFeed(
        fetched: DateTime.fromMillisecondsSinceEpoch(
          json['fetched'] as int,
          isUtc: true,
        ),
        articles: [
          for (final item in articles)
            if (item is Map<String, Object?>) Article.fromJson(item),
        ],
      );
    } catch (error) {
      developer.log('Could not read the cached feed $url', error: error);
      return null;
    }
  }

  /// Keeps [articles] as the feed at [url], fetched at [fetched].
  Future<void> write(
    String url,
    List<Article> articles,
    DateTime fetched,
  ) async {
    try {
      final index = await _readIndex();
      index[url] = fetched.millisecondsSinceEpoch;
      final kept = [
        for (final article in articles.take(perFeed))
          article.copyWith(content: const []).toJson(),
      ];
      await _storage.write(
        '$_prefix$url',
        jsonEncode({
          'fetched': fetched.millisecondsSinceEpoch,
          'articles': kept,
        }),
      );
      // Forget the feeds fetched longest ago.
      if (index.length > maxFeeds) {
        final oldest = index.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));
        for (final entry in oldest.take(index.length - maxFeeds)) {
          index.remove(entry.key);
          await _storage.delete('$_prefix${entry.key}');
        }
      }
      await _storage.write(indexKey, jsonEncode(index));
    } catch (error) {
      developer.log('Could not cache the feed $url', error: error);
    }
  }

  /// Every kept story, newest feeds first.
  Future<List<Article>> readAll() async {
    final index = await _readIndex();
    final urls = index.keys.toList()
      ..sort((a, b) => index[b]!.compareTo(index[a]!));
    return [for (final url in urls) ...?(await read(url))?.articles];
  }

  /// Forgets every kept feed.
  Future<void> clear() async {
    final index = await _readIndex();
    for (final url in index.keys) {
      await _storage.delete('$_prefix$url');
    }
    index.clear();
    await _storage.delete(indexKey);
  }

  Future<Map<String, int>> _readIndex() async {
    if (_index case final index?) return index;
    var index = <String, int>{};
    try {
      final text = await _storage.read(indexKey);
      if (text != null) {
        index = (jsonDecode(text) as Map<String, Object?>).map(
          (key, value) => MapEntry(key, value as int),
        );
      }
    } catch (error) {
      developer.log('Could not read the feed cache index', error: error);
    }
    return _index = index;
  }
}
