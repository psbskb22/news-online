import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/article_extractor.dart';
import 'package:news_online/app/news/catalog.dart';
import 'package:news_online/app/news/feed_cache.dart';
import 'package:news_online/app/news/feed_parser.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/news/topic.dart';

/// A feed's stories, fetched now or, without a connection, as kept from an
/// earlier fetch.
final class FeedResult {
  const FeedResult({
    required this.feed,
    required this.articles,
    required this.fetched,
    this.fromCache = false,
  });

  final Feed feed;
  final List<Article> articles;
  final DateTime fetched;

  /// Whether the fetch failed and these are the stories kept last time.
  final bool fromCache;
}

/// Where News Online's stories come from: the sources' feeds, the copies
/// kept of them, search, and articles' pages.
final class NewsRepository {
  NewsRepository({
    required this.client,
    required this.cache,
    this.sources = newsSources,
    bool? onWeb,
    bool? useIsolates,
    DateTime Function()? clock,
  }) : onWeb = onWeb ?? kIsWeb,
       useIsolates = useIsolates ?? !kIsWeb,
       _clock = clock ?? DateTime.now;

  final NewsClient client;
  final FeedCache cache;
  final List<NewsSource> sources;

  /// Whether this runs in a browser, which may only read [NewsSource]s that
  /// are browser-readable, can't search Google News and can't read
  /// articles' pages.
  final bool onWeb;

  /// Whether to parse feeds and pages away from the UI thread. Widget tests
  /// turn this off: isolates don't run in their fake time.
  final bool useIsolates;

  final DateTime Function() _clock;

  /// The sources this build can read.
  List<NewsSource> get availableSources => [
    for (final source in sources)
      if (!onWeb || source.browserReadable) source,
  ];

  /// Whether search reaches beyond the stories already loaded.
  bool get canSearchOnline => !onWeb;

  /// Whether the full text of articles can be fetched from their pages.
  bool get canReadFullText => !onWeb;

  /// The feeds for [topic] from the sources in [enabled] (all available
  /// sources when null), in the catalog's order.
  List<Feed> feedsFor(Topic topic, {Set<String>? enabled}) => [
    for (final source in availableSources)
      if (enabled == null || enabled.contains(source.id))
        ?source.feedFor(topic),
  ];

  /// Fetches [feed] and keeps a copy. When the fetch fails, returns the
  /// copy kept last time, or throws the [FetchException] when there is
  /// none. Throws a [FormatException] when the feed can't be read and there
  /// is no copy.
  Future<FeedResult> loadFeed(Feed feed) async {
    try {
      final body = await client.getText(Uri.parse(feed.url));
      final articles = await _run(
        () => parseFeed(body, source: feed.source, topic: feed.topic),
      );
      final fetched = _clock();
      unawaited(cache.write(feed.url, articles, fetched));
      return FeedResult(feed: feed, articles: articles, fetched: fetched);
    } on Exception {
      final cached = await cache.read(feed.url);
      if (cached == null) rethrow;
      return FeedResult(
        feed: feed,
        articles: cached.articles,
        fetched: cached.fetched,
        fromCache: true,
      );
    }
  }

  /// Stories about [query] from Google News, newest first. Throws a
  /// [FetchException] when they can't be fetched, and an
  /// [UnsupportedError] on the web.
  Future<List<Article>> searchOnline(String query) async {
    if (!canSearchOnline) {
      throw UnsupportedError('Browsers may not read Google News');
    }
    final body = await client.getText(googleNewsSearch(query));
    final articles = await _run(() => parseFeed(body, source: googleNews));
    return articles..sort(newestFirst);
  }

  /// Every story kept from earlier fetches.
  Future<List<Article>> cachedArticles() => cache.readAll();

  /// The story's text from its page, or an empty list when the page can't
  /// be fetched or the story can't be told apart from the rest of it.
  Future<List<ArticleBlock>> fullText(Article article) async {
    if (!canReadFullText) return const [];
    try {
      final page = await client.getText(Uri.parse(article.url));
      return await _run(() => extractArticle(page));
    } on Exception {
      return const [];
    }
  }

  Future<T> _run<T>(T Function() work) =>
      useIsolates ? compute((_) => work(), null) : Future.sync(work);
}

/// Orders articles newest first; those without a date go last.
int newestFirst(Article a, Article b) {
  final first = a.published;
  final second = b.published;
  if (first == null && second == null) return 0;
  if (first == null) return 1;
  if (second == null) return -1;
  return second.compareTo(first);
}
