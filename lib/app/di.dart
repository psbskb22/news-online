import 'package:http/http.dart' as http;
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:just_storage/just_storage.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/catalog.dart';
import 'package:news_online/app/news/feed_cache.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/news/news_repository.dart';
import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/platform/link_actions.dart';
import 'package:news_online/app/state/feed_store.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/state/search_store.dart';
import 'package:news_online/app/state/settings.dart';

/// The story open in the reader pane beside the list, on wide screens.
final class ReaderSelection {
  final article = Signal<Article?>(null);

  void dispose() => article.dispose();
}

/// Builds the app's services, reads what they keep, and registers them with
/// just_di. Call once before `runApp`; tests pass fakes.
Future<void> startServices({
  required JustKeyValueStorage storage,
  required http.Client httpClient,
  required LinkActions links,
  List<NewsSource> sources = newsSources,
  bool? onWeb,
  bool? useIsolates,
}) async {
  final settings = AppSettings(storage: storage);
  final bookmarks = Bookmarks(storage: storage);
  final history = ReadHistory(storage: storage);
  final repository = NewsRepository(
    client: NewsClient(http: httpClient),
    cache: FeedCache(storage: storage),
    sources: sources,
    onWeb: onWeb,
    useIsolates: useIsolates,
  );
  await (settings.load(), bookmarks.load(), history.load()).wait;
  final feeds = FeedStore(repository: repository, settings: settings);
  final search = SearchStore(
    repository: repository,
    feeds: feeds,
    storage: storage,
  );
  await search.load();

  JustDi.registerSingleton<AppSettings>(settings, dispose: (s) => s.dispose());
  JustDi.registerSingleton<Bookmarks>(bookmarks, dispose: (b) => b.dispose());
  JustDi.registerSingleton<ReadHistory>(history, dispose: (h) => h.dispose());
  JustDi.registerSingleton<NewsRepository>(
    repository,
    dispose: (r) => r.client.close(),
  );
  JustDi.registerSingleton<FeedStore>(feeds, dispose: (f) => f.dispose());
  JustDi.registerSingleton<SearchStore>(search, dispose: (s) => s.dispose());
  JustDi.registerSingleton<ReaderSelection>(
    ReaderSelection(),
    dispose: (r) => r.dispose(),
  );
  JustDi.registerSingleton<LinkActions>(links);
}
