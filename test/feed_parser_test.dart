import 'package:flutter_test/flutter_test.dart';
import 'package:news_online/app/news/catalog.dart';
import 'package:news_online/app/news/feed_parser.dart';
import 'package:news_online/app/news/topic.dart';

import 'support/fakes.dart';

void main() {
  group('RSS 2.0', () {
    const feed = '''<?xml version="1.0" encoding="UTF-8"?>
<rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:media="http://search.yahoo.com/mrss/" xmlns:atom="http://www.w3.org/2005/Atom" xmlns:content="http://purl.org/rss/1.0/modules/content/" version="2.0">
  <channel>
    <title>Example &gt; World</title>
    <item>
      <title>Rivers rise &amp; towns prepare</title>
      <atom:link href="https://example.com/live/rivers" rel="standout"></atom:link>
      <link>https://example.com/2026/12/08/rivers.html?utm_source=rss&amp;id=7</link>
      <description><![CDATA[Towns along the river <b>prepare</b> for floods.]]></description>
      <dc:creator>JANE DOE</dc:creator>
      <pubDate>Tue, 08 Dec 2026 18:37:29 +0000</pubDate>
      <media:content medium="image" width="240" url="https://img.example.com/small.jpg"/>
      <media:content medium="image" width="1200" url="https://img.example.com/large.jpg"/>
      <media:title>Not the headline</media:title>
    </item>
    <item>
      <title>No link here</title>
      <description>Left out.</description>
    </item>
    <item>
      <title>Video only</title>
      <link>https://example.com/video</link>
      <media:thumbnail url="https://img.example.com/clip.mp4" width="1920"/>
      <enclosure type="image/jpeg" url="https://img.example.com/still.jpg"/>
      <pubDate>Tue, 8 Dec 2026 22:44:41 +0530</pubDate>
    </item>
  </channel>
</rss>''';

    test('reads headlines, links, summaries, authors and dates', () {
      final articles = parseFeed(feed, source: alpha, topic: Topic.world);
      expect(articles, hasLength(2));
      final first = articles.first;
      expect(first.title, 'Rivers rise & towns prepare');
      // Tracking parameters go; the story's own stay.
      expect(first.url, 'https://example.com/2026/12/08/rivers.html?id=7');
      expect(first.summary, 'Towns along the river prepare for floods.');
      expect(first.author, 'Jane Doe');
      expect(first.published, DateTime.utc(2026, 12, 8, 18, 37, 29));
      expect(first.sourceId, 'alpha');
      expect(first.sourceName, 'Alpha News');
      expect(first.topic, Topic.world);
    });

    test('picks the widest picture and skips videos', () {
      final articles = parseFeed(feed, source: alpha);
      expect(articles[0].imageUrl, 'https://img.example.com/large.jpg');
      expect(articles[1].imageUrl, 'https://img.example.com/still.jpg');
    });

    test('turns zone offsets into UTC', () {
      final articles = parseFeed(feed, source: alpha);
      expect(articles[1].published, DateTime.utc(2026, 12, 8, 17, 14, 41));
    });

    test('keeps a description made of paragraphs as the story text', () {
      const guardianStyle = '''<rss version="2.0"><channel><item>
        <title>Athlete found</title>
        <link>https://example.com/athlete</link>
        <description>&lt;p&gt;First paragraph of the story.&lt;/p&gt;&lt;p&gt;Second paragraph of it.&lt;/p&gt; &lt;a href="https://example.com/athlete"&gt;Continue reading...&lt;/a&gt;</description>
      </item></channel></rss>''';
      final article = parseFeed(guardianStyle, source: alpha).single;
      expect(article.content.map((block) => block.text), [
        'First paragraph of the story.',
        'Second paragraph of it.',
      ]);
      expect(article.summary, startsWith('First paragraph of the story.'));
    });

    test('reads full content, with its headings', () {
      const withContent = '''<rss version="2.0" xmlns:content="http://purl.org/rss/1.0/modules/content/"><channel><item>
        <title>Long read</title>
        <link>https://example.com/long</link>
        <description>Short summary.</description>
        <content:encoded><![CDATA[<p>Opening paragraph.</p><h2>A heading</h2><p>Line one<br>line two.</p><p>The post Long read appeared first on Example.</p>]]></content:encoded>
      </item></channel></rss>''';
      final article = parseFeed(withContent, source: alpha).single;
      expect(article.content.map((block) => block.toString()), [
        'Opening paragraph.',
        '# A heading',
        'Line one line two.',
      ]);
    });
  });

  test('reads RSS 1.0 (RDF) feeds', () {
    const rdf = '''<?xml version="1.0" encoding="UTF-8"?>
<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns="http://purl.org/rss/1.0/" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel rdf:about="https://example.com/rss"><title>Top Stories</title></channel>
  <item rdf:about="https://example.com/a-1?maca=en-rss">
    <title>President&apos;s farewell tour</title>
    <link>https://example.com/a-1?maca=en-rss-en-top</link>
    <description>A long career ends.</description>
    <dc:date>2026-12-08T18:16:00Z</dc:date>
  </item>
</rdf:RDF>''';
    final article = parseFeed(rdf, source: alpha).single;
    expect(article.title, "President's farewell tour");
    expect(article.url, 'https://example.com/a-1');
    expect(article.published, DateTime.utc(2026, 12, 8, 18, 16));
    expect(article.imageUrl, isNull);
  });

  test('reads Atom feeds', () {
    const atom = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Example Tech</title>
  <entry>
    <author><name>Jay Peters</name></author>
    <title type="html"><![CDATA[A game joins a TV lineup]]></title>
    <link rel="alternate" type="text/html" href="https://example.com/games/1"/>
    <published>2026-12-08T14:23:46-05:00</published>
    <summary type="html"><![CDATA[A game comes to TVs [&#8230;]]]></summary>
    <content type="html"><![CDATA[<figure><img src="https://img.example.com/game.jpg" alt=""></figure><p>First paragraph.</p><p>Second paragraph.</p>]]></content>
  </entry>
</feed>''';
    final article = parseFeed(atom, source: alpha).single;
    expect(article.title, 'A game joins a TV lineup');
    expect(article.url, 'https://example.com/games/1');
    expect(article.author, 'Jay Peters');
    expect(article.published, DateTime.utc(2026, 12, 8, 19, 23, 46));
    expect(article.summary, 'A game comes to TVs […]');
    expect(article.imageUrl, 'https://img.example.com/game.jpg');
    expect(article.content, hasLength(2));
  });

  test('credits Google News results to their publisher', () {
    final articles = parseFeed(testSearchResults('rain'), source: googleNews);
    expect(articles, hasLength(2));
    expect(articles.first.title, 'Online result about rain');
    expect(articles.first.sourceName, 'Gamma Post');
    expect(articles.first.sourceId, 'google-news');
    // The description only repeats the headline and publisher.
    expect(articles.first.summary, isEmpty);
    // Google News links differ only in their query; both are kept.
    expect(articles.map((a) => a.url).toSet(), hasLength(2));
  });

  test('asks BBC for bigger pictures than its thumbnails', () {
    const bbc = '''<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/"><channel><item>
      <title>Story</title><link>https://www.bbc.co.uk/news/articles/x1?at_medium=RSS&amp;at_campaign=rss</link>
      <media:thumbnail width="240" height="135" url="https://ichef.bbci.co.uk/ace/standard/240/cpsprodpb/a/b.jpg"/>
    </item></channel></rss>''';
    final bbcSource = newsSources.firstWhere((source) => source.id == 'bbc');
    final article = parseFeed(bbc, source: bbcSource).single;
    expect(article.url, 'https://www.bbc.co.uk/news/articles/x1');
    expect(
      article.imageUrl,
      'https://ichef.bbci.co.uk/ace/standard/800/cpsprodpb/a/b.jpg',
    );
  });

  test('leaves out repeated stories', () {
    const repeated = '''<rss version="2.0"><channel>
      <item><title>One</title><link>https://www.example.com/one/</link></item>
      <item><title>One again</title><link>https://example.com/one?utm_medium=x</link></item>
    </channel></rss>''';
    expect(parseFeed(repeated, source: alpha), hasLength(1));
  });

  test('throws a FormatException for something that is not a feed', () {
    expect(
      () => parseFeed('<html><body>Hello</body></html>', source: alpha),
      throwsFormatException,
    );
    expect(
      () => parseFeed('not xml at all <', source: alpha),
      throwsFormatException,
    );
  });

  test('dedupeKey ignores www, queries, fragments and trailing slashes', () {
    expect(
      dedupeKey('https://www.example.com/a/b/?x=1#top'),
      dedupeKey('https://example.com/a/b'),
    );
    expect(
      cleanLink('https://ndtv.com/story-1#publisher=newsstand'),
      'https://ndtv.com/story-1',
    );
  });
}
