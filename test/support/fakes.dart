import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_storage/just_storage.dart';
import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/platform/link_actions.dart';

/// Keeps values in memory: real files never finish in widget tests' fake
/// time.
class MemoryStorage extends JustKeyValueStorage {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clear() async => values.clear();

  @override
  Future<bool> containsKey(String key) async => values.containsKey(key);

  @override
  Future<Map<String, String>> readAll() async => Map.of(values);

  @override
  Stream<String?> watch(String key) => const Stream.empty();

  @override
  Stream<StorageChange> get changes => const Stream.empty();
}

/// Records what was shared and opened.
class FakeLinkActions implements LinkActions {
  FakeLinkActions({this.shareResult = ShareResult.shared});

  ShareResult shareResult;
  final shared = <String>[];
  final opened = <String>[];

  @override
  Future<ShareResult> share({
    required String title,
    required String url,
  }) async {
    shared.add(url);
    return shareResult;
  }

  @override
  Future<bool> open(String url) async {
    opened.add(url);
    return true;
  }
}

/// A news source that only exists in tests; browsers may read it.
const alpha = NewsSource(
  id: 'alpha',
  name: 'Alpha News',
  homepage: 'https://alpha.example',
  color: 0xFF1E88E5,
  browserReadable: true,
  feeds: {
    Topic.top: 'https://alpha.example/top.xml',
    Topic.world: 'https://alpha.example/world.xml',
    Topic.technology: 'https://alpha.example/technology.xml',
    Topic.sports: 'https://alpha.example/sports.xml',
  },
);

/// A news source that only exists in tests; browsers may not read it.
const beta = NewsSource(
  id: 'beta',
  name: 'Beta Times',
  homepage: 'https://beta.example',
  color: 0xFF43A047,
  feeds: {
    Topic.top: 'https://beta.example/top.xml',
    Topic.india: 'https://beta.example/india.xml',
    Topic.technology: 'https://beta.example/technology.xml',
  },
);

const testSources = [alpha, beta];

/// When the test feeds' stories were published: story n is n hours before
/// this.
final testNow = DateTime.utc(2026, 12, 9, 12);

/// An RSS 2.0 feed of [count] stories from [source] on [topic].
String testFeed(NewsSource source, Topic topic, {int count = 5}) {
  final items = StringBuffer();
  for (var n = 1; n <= count; n++) {
    final date = testNow.subtract(Duration(hours: n));
    items.write('''
    <item>
      <title>${source.name} ${topic.label} story $n</title>
      <link>${source.homepage}/${topic.name}/story-$n</link>
      <description>Summary of ${topic.label.toLowerCase()} story $n from ${source.name}.</description>
      <pubDate>${_rfc822(date)}</pubDate>
    </item>''');
  }
  return '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
  <channel>
    <title>${source.name}</title>
    $items
  </channel>
</rss>''';
}

/// A story's web page, with five paragraphs of text in an <article>.
String testPage(String title) =>
    '''<!DOCTYPE html>
<html><head><title>$title</title></head>
<body>
  <nav><a href="/">Home</a> <a href="/world">World</a></nav>
  <article>
    <h1>$title</h1>
    ${[for (var n = 1; n <= 5; n++) '<p>Paragraph $n of the whole story, long enough to be part of the text people came to read today.</p>'].join('\n')}
  </article>
  <footer><p>Copyright Alpha News. All rights reserved.</p></footer>
</body></html>''';

/// Google News search results for [query]: two stories.
String testSearchResults(String query) =>
    '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>"$query" - Google News</title>
  <item>
    <title>Online result about $query - Gamma Post</title>
    <link>https://news.google.com/rss/articles/abc123?oc=5</link>
    <pubDate>${_rfc822(testNow.subtract(const Duration(minutes: 30)))}</pubDate>
    <description>&lt;a href="https://news.google.com/rss/articles/abc123?oc=5"&gt;Online result about $query&lt;/a&gt;&amp;nbsp;&lt;font color="#6f6f6f"&gt;Gamma Post&lt;/font&gt;</description>
    <source url="https://gamma.example">Gamma Post</source>
  </item>
  <item>
    <title>Second online result about $query - Delta Daily</title>
    <link>https://news.google.com/rss/articles/def456?oc=5</link>
    <pubDate>${_rfc822(testNow.subtract(const Duration(days: 2)))}</pubDate>
    <source url="https://delta.example">Delta Daily</source>
  </item>
</channel></rss>''';

/// The test network: the test sources' feeds, their stories' pages, and
/// Google News search. [offline] makes every request fail as without a
/// connection; [failing] lists hosts that answer 500.
class FakeNews {
  var offline = false;
  final failing = <String>{};
  final requests = <Uri>[];

  /// Overrides answers for whole addresses.
  final overrides = <String, String>{};

  http.Client get client => MockClient((request) async {
    requests.add(request.url);
    if (offline) {
      throw http.ClientException('Network is unreachable', request.url);
    }
    if (failing.contains(request.url.host)) return http.Response('Oops', 500);
    final url = request.url.toString();
    if (overrides[url] case final body?) return _ok(body);
    for (final source in testSources) {
      for (final MapEntry(key: topic, value: feed) in source.feeds.entries) {
        if (feed == url) return _ok(testFeed(source, topic));
      }
      if (url.startsWith(source.homepage)) {
        return _ok(testPage(url.split('/').last), type: 'text/html');
      }
    }
    if (request.url.host == 'news.google.com') {
      return _ok(testSearchResults(request.url.queryParameters['q'] ?? ''));
    }
    return http.Response('Not found', 404);
  });

  static http.Response _ok(String body, {String type = 'application/xml'}) =>
      http.Response.bytes(
        utf8.encode(body),
        200,
        headers: {'content-type': '$type; charset=utf-8'},
      );
}

String _rfc822(DateTime time) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  String two(int n) => n.toString().padLeft(2, '0');
  final t = time.toUtc();
  return '${days[t.weekday - 1]}, ${two(t.day)} ${months[t.month - 1]} ${t.year} '
      '${two(t.hour)}:${two(t.minute)}:${two(t.second)} GMT';
}
