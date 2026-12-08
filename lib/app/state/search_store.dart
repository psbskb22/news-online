import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:just_signals/just_signals.dart';
import 'package:just_storage/just_storage.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/feed_parser.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/news/news_repository.dart';
import 'package:news_online/app/state/feed_store.dart';

enum SearchStatus { idle, searching, done }

/// The answer to one search.
final class SearchState {
  const SearchState({
    this.query = '',
    this.status = SearchStatus.idle,
    this.results = const [],
    this.onlineFailure,
  });

  final String query;
  final SearchStatus status;

  /// Matching stories, newest first.
  final List<Article> results;

  /// Why online search failed, when it did; [results] then holds only the
  /// stories found in the app.
  final FetchFailure? onlineFailure;
}

/// Search: the stories loaded or kept in the app, and Google News where the
/// app may read it (not in browsers).
final class SearchStore {
  SearchStore({
    required this._repository,
    required this._feeds,
    required this._storage,
    this.debounce = const Duration(milliseconds: 450),
    this.maxRecent = 8,
  });

  static const recentKey = 'search.recent';

  final NewsRepository _repository;
  final FeedStore _feeds;
  final JustKeyValueStorage _storage;
  final Duration debounce;
  final int maxRecent;

  final state = Signal<SearchState>(const SearchState());

  /// Searches made, newest first.
  final recent = Signal<List<String>>(const []);

  Timer? _timer;
  var _generation = 0;
  var _everyTopicLoaded = false;

  bool get searchesOnline => _repository.canSearchOnline;

  Future<void> load() async {
    try {
      final text = await _storage.read(recentKey);
      if (text == null) return;
      recent.value = [
        for (final item in jsonDecode(text) as List<Object?>) item as String,
      ];
    } catch (error) {
      developer.log('Could not read the recent searches', error: error);
    }
  }

  /// Searches for [query] once typing has paused for [debounce].
  void schedule(String query) {
    _timer?.cancel();
    if (query.trim().isEmpty) {
      clear();
      return;
    }
    _timer = Timer(debounce, () => unawaited(search(query, remember: false)));
  }

  /// Searches for [query] now and, when [remember] is true, adds it to the
  /// recent searches.
  Future<void> search(String query, {bool remember = true}) async {
    _timer?.cancel();
    final text = query.trim();
    if (text.isEmpty) {
      clear();
      return;
    }
    if (remember) unawaited(_remember(text));
    final generation = ++_generation;
    final local = await _searchLocal(text);
    if (generation != _generation) return;
    // Where Google News can't be read, every topic's first stories are
    // loaded (once) so there is more in the app to search.
    final widen = !searchesOnline && !_everyTopicLoaded;
    state.value = SearchState(
      query: text,
      status: searchesOnline || widen
          ? SearchStatus.searching
          : SearchStatus.done,
      results: local,
    );
    if (widen) {
      await _feeds.loadEveryTopic();
      _everyTopicLoaded = true;
      if (generation != _generation) return;
      state.value = SearchState(
        query: text,
        status: SearchStatus.done,
        results: await _searchLocal(text),
      );
    }
    if (!searchesOnline) return;
    FetchFailure? failure;
    var online = const <Article>[];
    try {
      online = await _repository.searchOnline(text);
    } on FetchException catch (error) {
      failure = error.failure;
    } on FormatException {
      failure = FetchFailure.unreadable;
    }
    if (generation != _generation) return;
    final seen = {for (final article in local) dedupeKey(article.url)};
    state.value = SearchState(
      query: text,
      status: SearchStatus.done,
      results: [
        ...local,
        for (final article in online)
          if (seen.add(dedupeKey(article.url))) article,
      ]..sort(newestFirst),
      onlineFailure: failure,
    );
  }

  void clear() {
    _timer?.cancel();
    _generation++;
    state.value = const SearchState();
  }

  Future<void> forget(String query) async {
    recent.value = [
      for (final item in recent.value)
        if (item != query) item,
    ];
    await _storage.write(recentKey, jsonEncode(recent.value));
  }

  Future<void> _remember(String query) async {
    recent.value = [
      query,
      for (final item in recent.value)
        if (item.toLowerCase() != query.toLowerCase()) item,
    ].take(maxRecent).toList();
    await _storage.write(recentKey, jsonEncode(recent.value));
  }

  /// Stories in the app whose headline or summary has every word of
  /// [query], each at the start of a word ("space" finds "SpaceX", not
  /// "airspace").
  Future<List<Article>> _searchLocal(String query) async {
    final words = [
      for (final word in query.toLowerCase().split(RegExp(r'\s+')))
        if (word.isNotEmpty)
          RegExp('(^|[^\\p{L}\\p{N}])${RegExp.escape(word)}', unicode: true),
    ];
    final pool = [
      ..._feeds.loadedArticles,
      ...await _repository.cachedArticles(),
    ];
    final seen = <String>{};
    final matches = <Article>[];
    for (final article in pool) {
      final text = '${article.title} ${article.summary}'.toLowerCase();
      if (words.every((word) => word.hasMatch(text)) &&
          seen.add(dedupeKey(article.url))) {
        matches.add(article);
      }
    }
    return matches..sort(newestFirst);
  }

  void dispose() {
    _timer?.cancel();
    state.dispose();
    recent.dispose();
  }
}
