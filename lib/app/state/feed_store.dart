import 'dart:async';

import 'package:just_signals/just_signals.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/feed_parser.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/news/news_repository.dart';
import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/state/settings.dart';

/// What a [TopicFeed] is doing.
enum FeedStatus {
  /// Nothing loaded yet.
  idle,

  /// Loading the first stories, with nothing to show yet.
  loading,

  /// Showing stories; [FeedState.loadingMore] says whether more are coming.
  ready,

  /// Nothing could be loaded; [FeedState.failure] says why.
  failed,
}

/// What one home-screen section shows.
final class FeedState {
  const FeedState({
    this.status = FeedStatus.idle,
    this.articles = const [],
    this.loadingMore = false,
    this.refreshing = false,
    this.hasMore = false,
    this.offline = false,
    this.failure,
    this.failedSources = const {},
    this.updated,
  });

  final FeedStatus status;

  /// The stories so far: each batch of feeds newest first, later batches
  /// after earlier ones, without repeats.
  final List<Article> articles;

  /// Whether the next feeds are being fetched for infinite scroll.
  final bool loadingMore;

  /// Whether pull to refresh is fetching the first feeds again.
  final bool refreshing;

  /// Whether some feeds haven't been fetched yet.
  final bool hasMore;

  /// Whether some stories are copies kept from earlier because their feeds
  /// couldn't be fetched.
  final bool offline;

  /// Why nothing could be loaded, when [status] is [FeedStatus.failed].
  final FetchFailure? failure;

  /// Names of the sources whose feeds couldn't be fetched.
  final Set<String> failedSources;

  /// When the stories shown were fetched.
  final DateTime? updated;

  bool get isEmpty => status == FeedStatus.ready && articles.isEmpty;

  FeedState copyWith({
    FeedStatus? status,
    List<Article>? articles,
    bool? loadingMore,
    bool? refreshing,
    bool? hasMore,
    bool? offline,
    FetchFailure? failure,
    Set<String>? failedSources,
    DateTime? updated,
  }) => FeedState(
    status: status ?? this.status,
    articles: articles ?? this.articles,
    loadingMore: loadingMore ?? this.loadingMore,
    refreshing: refreshing ?? this.refreshing,
    hasMore: hasMore ?? this.hasMore,
    offline: offline ?? this.offline,
    failure: failure ?? this.failure,
    failedSources: failedSources ?? this.failedSources,
    updated: updated ?? this.updated,
  );
}

/// The stories of one home-screen section, fetched a few feeds at a time:
/// the first feeds when it opens and on refresh, the next ones as someone
/// scrolls near the end (infinite scroll).
final class TopicFeed {
  TopicFeed({
    required this.section,
    required this._repository,
    required this._feeds,
    this.batchSize = 3,
    this.perFeed = 20,
  });

  final HomeSection section;
  final NewsRepository _repository;

  /// The feeds to read, best first; asked again on each refresh, so
  /// changes to followed topics and hidden sources apply.
  final List<Feed> Function() _feeds;

  /// How many feeds are fetched at a time.
  final int batchSize;

  /// The most stories taken from one feed.
  final int perFeed;

  final state = Signal<FeedState>(const FeedState());

  List<Feed> _plan = const [];
  var _next = 0;
  var _generation = 0;

  /// Loads the first stories if nothing is loaded yet.
  Future<void> ensureLoaded() async {
    if (state.peek().status == FeedStatus.idle) await refresh();
  }

  /// Fetches the first feeds again and shows only their stories.
  Future<void> refresh() async {
    final generation = ++_generation;
    _plan = _feeds();
    _next = 0;
    final current = state.peek();
    state.value = current.articles.isEmpty
        ? const FeedState(status: FeedStatus.loading)
        : current.copyWith(refreshing: true, loadingMore: false);
    if (_plan.isEmpty) {
      state.value = const FeedState(status: FeedStatus.ready);
      return;
    }
    final batch = await _loadBatch();
    if (generation != _generation) return;
    if (batch.results.isEmpty) {
      // Nothing came: keep what was shown, or say why there's nothing.
      state.value = current.articles.isNotEmpty
          ? current.copyWith(
              refreshing: false,
              offline: batch.failure == FetchFailure.network,
              failedSources: batch.failedSources,
            )
          : FeedState(
              status: FeedStatus.failed,
              failure: batch.failure,
              failedSources: batch.failedSources,
              hasMore: _next < _plan.length,
            );
      return;
    }
    state.value = FeedState(
      status: FeedStatus.ready,
      articles: _merge(const [], batch.results),
      hasMore: _next < _plan.length,
      offline: batch.results.any((result) => result.fromCache),
      failedSources: batch.failedSources,
      updated: batch.updated,
    );
  }

  /// Fetches the next feeds and adds their stories after the ones shown.
  Future<void> loadMore() async {
    final current = state.peek();
    if (current.status != FeedStatus.ready ||
        current.loadingMore ||
        current.refreshing ||
        _next >= _plan.length) {
      return;
    }
    final generation = _generation;
    state.value = current.copyWith(loadingMore: true);
    final batch = await _loadBatch();
    if (generation != _generation) return;
    final latest = state.peek();
    state.value = latest.copyWith(
      articles: _merge(latest.articles, batch.results),
      loadingMore: false,
      hasMore: _next < _plan.length,
      offline: latest.offline || batch.results.any((r) => r.fromCache),
      failedSources: {...latest.failedSources, ...batch.failedSources},
    );
  }

  /// Fetches up to [batchSize] feeds from the plan, all at once.
  Future<_Batch> _loadBatch() async {
    final feeds = _plan.skip(_next).take(batchSize).toList();
    _next += feeds.length;
    final results = <FeedResult>[];
    final failed = <String>{};
    final failures = <FetchFailure>[];
    await Future.wait([
      for (final feed in feeds)
        _repository
            .loadFeed(feed)
            .then(
              results.add,
              onError: (Object error) {
                failed.add(feed.source.name);
                failures.add(
                  error is FetchException
                      ? error.failure
                      : FetchFailure.unreadable,
                );
              },
            ),
    ]);
    // Keep the plan's order, not the order the answers came in.
    results.sort(
      (a, b) => feeds.indexOf(a.feed).compareTo(feeds.indexOf(b.feed)),
    );
    final failure = failures.contains(FetchFailure.network)
        ? FetchFailure.network
        : failures.firstOrNull;
    DateTime? updated;
    for (final result in results) {
      if (updated == null || result.fetched.isAfter(updated)) {
        updated = result.fetched;
      }
    }
    return _Batch(results, failed, failure, updated);
  }

  /// [shown] followed by the new stories in [results], newest first,
  /// leaving out any already shown.
  List<Article> _merge(List<Article> shown, List<FeedResult> results) {
    final seen = {for (final article in shown) dedupeKey(article.url)};
    final titles = {for (final article in shown) _titleKey(article.title)};
    final added = <Article>[];
    for (final result in results) {
      for (final article in result.articles.take(perFeed)) {
        if (seen.add(dedupeKey(article.url)) &&
            titles.add(_titleKey(article.title))) {
          added.add(article);
        }
      }
    }
    added.sort(newestFirst);
    return List.unmodifiable([...shown, ...added]);
  }

  static String _titleKey(String title) =>
      title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  void dispose() {
    _generation++;
    state.dispose();
  }
}

final class _Batch {
  const _Batch(this.results, this.failedSources, this.failure, this.updated);

  final List<FeedResult> results;
  final Set<String> failedSources;
  final FetchFailure? failure;
  final DateTime? updated;
}

/// The home screen's sections and their feeds.
final class FeedStore {
  FeedStore({
    required this.repository,
    required this.settings,
    this.batchSize = 3,
  }) {
    // Followed topics and shown sources change what each section reads;
    // sections already loaded load again.
    _settingsWatch = Effect(() {
      settings.followedTopics.value;
      settings.hiddenSources.value;
      untracked(_reloadLoaded);
      return null;
    });
  }

  final NewsRepository repository;
  final AppSettings settings;
  final int batchSize;

  /// The section on screen.
  final selected = Signal<HomeSection>(const HomeSection.forYou());

  final _feeds = <HomeSection, TopicFeed>{};
  late final Effect _settingsWatch;
  var _started = false;

  /// The sections on the home screen: "For you", then every topic, the
  /// followed ones first.
  List<HomeSection> get sections {
    final followed = settings.followedTopics.value;
    return [
      const HomeSection.forYou(),
      for (final topic in followed) HomeSection.topic(topic),
      for (final topic in Topic.values)
        if (!followed.contains(topic)) HomeSection.topic(topic),
    ];
  }

  /// The feed of [section], created the first time it's asked for.
  TopicFeed feedOf(HomeSection section) => _feeds.putIfAbsent(
    section,
    () => TopicFeed(
      section: section,
      repository: repository,
      feeds: () => _plan(section),
      batchSize: batchSize,
    ),
  );

  /// Loads the first stories of every topic not loaded yet, so a search
  /// in the app has more to look through.
  Future<void> loadEveryTopic() => Future.wait([
    for (final topic in Topic.values)
      feedOf(HomeSection.topic(topic)).ensureLoaded(),
  ]);

  /// Every story loaded in any section.
  List<Article> get loadedArticles => [
    for (final feed in _feeds.values) ...feed.state.peek().articles,
  ];

  /// The feeds a section reads, best first. "For you" takes turns between
  /// the followed topics, so its first stories cover all of them.
  List<Feed> _plan(HomeSection section) {
    final shown = {
      for (final source in repository.availableSources)
        if (!settings.hiddenSources.peek().contains(source.id)) source.id,
    };
    if (section.topic case final topic?) {
      return repository.feedsFor(topic, enabled: shown);
    }
    // Each topic starts its turn at a different source, so the first
    // stories come from several publishers.
    final followed = settings.followedTopics.peek();
    final perTopic = [
      for (final (index, topic) in followed.indexed)
        _rotate(repository.feedsFor(topic, enabled: shown), index),
    ];
    final plan = <Feed>[];
    final seen = <String>{};
    for (
      var round = 0;
      perTopic.any((feeds) => round < feeds.length);
      round++
    ) {
      for (final feeds in perTopic) {
        if (round < feeds.length && seen.add(feeds[round].url)) {
          plan.add(feeds[round]);
        }
      }
    }
    return plan;
  }

  static List<Feed> _rotate(List<Feed> feeds, int by) {
    if (feeds.isEmpty) return feeds;
    final start = by % feeds.length;
    return [...feeds.skip(start), ...feeds.take(start)];
  }

  void _reloadLoaded() {
    if (!_started) {
      _started = true;
      return;
    }
    for (final feed in _feeds.values) {
      if (feed.state.peek().status != FeedStatus.idle) {
        unawaited(feed.refresh());
      }
    }
  }

  void dispose() {
    _settingsWatch.dispose();
    for (final feed in _feeds.values) {
      feed.dispose();
    }
    selected.dispose();
  }
}
