import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/feed_cache.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/news/news_repository.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/state/feed_store.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/state/search_store.dart';
import 'package:news_online/app/state/settings.dart';

import 'support/fakes.dart';

void main() {
  late FakeNews network;
  late MemoryStorage storage;

  NewsRepository repository({bool onWeb = false}) => NewsRepository(
    client: NewsClient(http: network.client),
    cache: FeedCache(storage: storage),
    sources: testSources,
    onWeb: onWeb,
    useIsolates: false,
    clock: () => testNow,
  );

  setUp(() {
    network = FakeNews();
    storage = MemoryStorage();
  });

  group('NewsRepository', () {
    test('only offers browser-readable sources on the web', () {
      expect(repository().availableSources, testSources);
      expect(repository(onWeb: true).availableSources, [alpha]);
      expect(repository(onWeb: true).canSearchOnline, isFalse);
      expect(repository(onWeb: true).canReadFullText, isFalse);
    });

    test('lists a topic\'s feeds from the shown sources', () {
      final repo = repository();
      expect(repo.feedsFor(Topic.technology).map((f) => f.source.id), [
        'alpha',
        'beta',
      ]);
      expect(
        repo.feedsFor(Topic.technology, enabled: {'beta'}).map((f) => f.url),
        ['https://beta.example/technology.xml'],
      );
      expect(repo.feedsFor(Topic.health), isEmpty);
    });

    test('keeps a copy of each feed and falls back to it offline', () async {
      final repo = repository();
      final feed = alpha.feedFor(Topic.top)!;
      final fresh = await repo.loadFeed(feed);
      expect(fresh.fromCache, isFalse);
      expect(fresh.articles, hasLength(5));
      await pumpEventQueue();

      network.offline = true;
      final kept = await repo.loadFeed(feed);
      expect(kept.fromCache, isTrue);
      expect(
        kept.articles.map((a) => a.title),
        fresh.articles.map((a) => a.title),
      );
      expect(kept.fetched, testNow);
    });

    test('says why a feed failed when there is no copy', () async {
      network.offline = true;
      await expectLater(
        repository().loadFeed(alpha.feedFor(Topic.top)!),
        throwsA(
          isA<FetchException>().having(
            (e) => e.failure,
            'failure',
            FetchFailure.network,
          ),
        ),
      );
      network
        ..offline = false
        ..failing.add('alpha.example');
      await expectLater(
        repository().loadFeed(alpha.feedFor(Topic.top)!),
        throwsA(
          isA<FetchException>().having(
            (e) => e.failure,
            'failure',
            FetchFailure.server,
          ),
        ),
      );
    });

    test('reads the whole story from its page', () async {
      final article = (await repository().loadFeed(alpha.feedFor(Topic.top)!))
          .articles
          .first;
      final text = await repository().fullText(article);
      expect(text.first, const ArticleBlock('story-1', isHeading: true));
      expect(text.where((b) => !b.isHeading), hasLength(5));
      expect(await repository(onWeb: true).fullText(article), isEmpty);
    });
  });

  group('TopicFeed', () {
    late AppSettings settings;
    late FeedStore store;

    setUp(() {
      settings = AppSettings(storage: storage);
      store = FeedStore(
        repository: repository(),
        settings: settings,
        batchSize: 1,
      );
    });

    tearDown(() => store.dispose());

    test('loads the first feeds, newest first, then more on demand', () async {
      final feed = store.feedOf(const HomeSection.topic(Topic.technology));
      expect(feed.state.value.status, FeedStatus.idle);
      final loading = feed.refresh();
      expect(feed.state.value.status, FeedStatus.loading);
      await loading;
      var state = feed.state.value;
      expect(state.status, FeedStatus.ready);
      expect(state.articles, hasLength(5));
      expect(state.articles.first.title, 'Alpha News Technology story 1');
      expect(state.hasMore, isTrue);
      expect(state.updated, testNow);

      await feed.loadMore();
      state = feed.state.value;
      expect(state.articles, hasLength(10));
      // The next feed's stories come after the ones already shown.
      expect(state.articles[5].sourceName, 'Beta Times');
      expect(state.hasMore, isFalse);

      // Nothing left: loading more changes nothing.
      await feed.loadMore();
      expect(feed.state.value.articles, hasLength(10));
    });

    test('refresh starts again from the first feeds', () async {
      final feed = store.feedOf(const HomeSection.topic(Topic.technology));
      await feed.refresh();
      await feed.loadMore();
      await feed.refresh();
      expect(feed.state.value.articles, hasLength(5));
      expect(feed.state.value.hasMore, isTrue);
    });

    test('fails with a reason when nothing loads', () async {
      network.offline = true;
      final feed = store.feedOf(const HomeSection.topic(Topic.sports));
      await feed.refresh();
      expect(feed.state.value.status, FeedStatus.failed);
      expect(feed.state.value.failure, FetchFailure.network);
      expect(feed.state.value.failedSources, {'Alpha News'});

      network.offline = false;
      await feed.refresh();
      expect(feed.state.value.status, FeedStatus.ready);
      expect(feed.state.value.offline, isFalse);
    });

    test('shows kept stories, marked offline, without a connection', () async {
      final feed = store.feedOf(const HomeSection.topic(Topic.sports));
      await feed.refresh();
      await pumpEventQueue();
      network.offline = true;
      await feed.refresh();
      expect(feed.state.value.status, FeedStatus.ready);
      expect(feed.state.value.offline, isTrue);
      expect(feed.state.value.articles, hasLength(5));
    });

    test('For you takes turns between the followed topics', () async {
      await settings.setFollowedTopics([Topic.top, Topic.india, Topic.sports]);
      final feed = store.feedOf(const HomeSection.forYou());
      await feed.refresh();
      // One feed per batch: first the top stories, then India, then sports.
      expect(feed.state.value.articles.first.topic, Topic.top);
      await feed.loadMore();
      expect(feed.state.value.articles.last.topic, Topic.india);
      await feed.loadMore();
      expect(feed.state.value.articles.last.topic, Topic.sports);
    });

    test('hidden sources are left out, and loaded sections reload', () async {
      final feed = store.feedOf(const HomeSection.topic(Topic.top));
      await feed.refresh();
      expect(feed.state.value.articles.first.sourceId, 'alpha');
      await settings.setSourceShown('alpha', shown: false);
      await pumpEventQueue();
      expect(feed.state.value.articles.map((a) => a.sourceId).toSet(), {
        'beta',
      });
    });

    test('the home screen lists followed topics first', () async {
      await settings.setFollowedTopics([Topic.sports, Topic.world]);
      final labels = store.sections.map((s) => s.label).take(4);
      expect(labels, ['For you', 'Sports', 'World', 'Top stories']);
    });
  });

  group('Bookmarks', () {
    const article = Article(
      url: 'https://alpha.example/top/story-1',
      title: 'Story one',
      sourceId: 'alpha',
      sourceName: 'Alpha News',
    );
    const other = Article(
      url: 'https://alpha.example/top/story-2',
      title: 'Story two',
      sourceId: 'alpha',
      sourceName: 'Alpha News',
    );

    test('saves, forgets and keeps stories between runs', () async {
      var time = DateTime(2026, 12, 9, 9);
      final bookmarks = Bookmarks(storage: storage, clock: () => time);
      expect(await bookmarks.toggle(article), isTrue);
      time = time.add(const Duration(minutes: 1));
      await bookmarks.save(other);
      expect(bookmarks.saved.value.map((s) => s.article.title), [
        'Story two',
        'Story one',
      ]);

      final again = Bookmarks(storage: storage);
      await again.load();
      expect(again.isSaved(article.url), isTrue);
      expect(again.saved.value, hasLength(2));

      expect(await bookmarks.toggle(article), isFalse);
      expect(bookmarks.isSaved(article.url), isFalse);
    });

    test('an undone removal goes back where it was', () async {
      var time = DateTime(2026, 12, 9, 9);
      final bookmarks = Bookmarks(storage: storage, clock: () => time);
      await bookmarks.save(article);
      time = time.add(const Duration(minutes: 1));
      await bookmarks.save(other);
      final removed = bookmarks.saved.value.last;
      await bookmarks.remove(article.url);
      await bookmarks.save(removed.article, saved: removed.saved);
      expect(bookmarks.saved.value.last.article, article);
    });

    test('keeps the story text found later, for reading offline', () async {
      final bookmarks = Bookmarks(storage: storage);
      await bookmarks.save(article);
      expect(bookmarks.saved.value.single.readableOffline, isFalse);
      await bookmarks.attachContent(article.url, const [ArticleBlock('Text.')]);
      expect(bookmarks.saved.value.single.readableOffline, isTrue);
      // Saving the feed's copy again keeps the text.
      await bookmarks.save(article);
      expect(bookmarks.find(article.url)!.content, const [
        ArticleBlock('Text.'),
      ]);
    });
  });

  test('ReadHistory remembers the latest stories opened', () async {
    final history = ReadHistory(storage: storage, limit: 2);
    await history.markRead('a');
    await history.markRead('b');
    await history.markRead('c');
    expect(history.read.value, {'b', 'c'});
    final again = ReadHistory(storage: storage);
    await again.load();
    expect(again.isRead('c'), isTrue);
    await again.clear();
    expect(again.read.value, isEmpty);
  });

  test('AppSettings keeps choices between runs', () async {
    final settings = AppSettings(storage: storage);
    expect(settings.themeMode.value, ThemeMode.dark);
    await settings.setThemeMode(ThemeMode.light);
    await settings.setFollowedTopics([Topic.science, Topic.health]);
    await settings.setSourceShown('beta', shown: false);
    await settings.setReaderScale(5);
    await settings.finishOnboarding();
    // At least one topic stays followed.
    await settings.setFollowedTopics([]);

    final again = AppSettings(storage: storage);
    await again.load();
    expect(again.themeMode.value, ThemeMode.light);
    expect(again.followedTopics.value, [Topic.science, Topic.health]);
    expect(again.hiddenSources.value, {'beta'});
    expect(again.readerScale.value, maxReaderScale);
    expect(again.onboarded.value, isTrue);
  });

  group('SearchStore', () {
    late AppSettings settings;
    late FeedStore feeds;

    SearchStore search({bool onWeb = false}) {
      settings = AppSettings(storage: storage);
      final repo = repository(onWeb: onWeb);
      feeds = FeedStore(repository: repo, settings: settings);
      return SearchStore(repository: repo, feeds: feeds, storage: storage);
    }

    test('finds stories in the app and on Google News', () async {
      final store = search();
      await feeds.feedOf(const HomeSection.topic(Topic.sports)).refresh();
      await store.search('sports story 2');
      final state = store.state.value;
      expect(state.status, SearchStatus.done);
      expect(state.results.map((a) => a.title), [
        'Online result about sports story 2',
        'Alpha News Sports story 2',
        'Second online result about sports story 2',
      ]);
      expect(state.onlineFailure, isNull);
      expect(store.recent.value, ['sports story 2']);
      feeds.dispose();
    });

    test('in browsers, searches every topic\'s latest stories', () async {
      final store = search(onWeb: true);
      await feeds.feedOf(const HomeSection.topic(Topic.sports)).refresh();
      // Only sports is open, but every topic is loaded for the search.
      await store.search('Story 3');
      expect(store.state.value.status, SearchStatus.done);
      expect(
        store.state.value.results.map((a) => a.title),
        unorderedEquals([
          'Alpha News Top stories story 3',
          'Alpha News World story 3',
          'Alpha News Technology story 3',
          'Alpha News Sports story 3',
        ]),
      );
      expect(
        network.requests.where((u) => u.host == 'news.google.com'),
        isEmpty,
      );

      // Topics load once; later searches use what is there.
      final asked = network.requests.length;
      await store.search('Story 4');
      expect(network.requests, hasLength(asked));
      expect(store.state.value.results, hasLength(4));
      feeds.dispose();
    });

    test('matches words from their start', () async {
      network.overrides['https://alpha.example/top.xml'] =
          '''<rss version="2.0"><channel>
        <item><title>SpaceX launches again</title><link>https://alpha.example/a</link></item>
        <item><title>Airspace closed for drills</title><link>https://alpha.example/b</link></item>
      </channel></rss>''';
      final store = search(onWeb: true);
      await store.search('space');
      expect(store.state.value.results.map((a) => a.title), [
        'SpaceX launches again',
      ]);
      feeds.dispose();
    });

    test('says when Google News could not be reached', () async {
      final store = search();
      network.failing.add('news.google.com');
      await store.search('anything');
      expect(store.state.value.results, isEmpty);
      expect(store.state.value.onlineFailure, FetchFailure.server);
      feeds.dispose();
    });

    test('remembers recent searches once each, newest first', () async {
      final store = search();
      await store.search('one');
      await store.search('two');
      await store.search('ONE');
      expect(store.recent.value, ['ONE', 'two']);
      await store.forget('two');
      expect(store.recent.value, ['ONE']);
      final again = search();
      await again.load();
      expect(again.recent.value, ['ONE']);
      feeds.dispose();
    });
  });
}
