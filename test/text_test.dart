import 'package:flutter_test/flutter_test.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/article_extractor.dart';
import 'package:news_online/app/news/dates.dart';
import 'package:news_online/app/news/html_text.dart';

void main() {
  group('parseFeedDate', () {
    test('reads RFC 822 dates with offsets and zone names', () {
      expect(
        parseFeedDate('Tue, 08 Dec 2026 19:37:19 +0000'),
        DateTime.utc(2026, 12, 8, 19, 37, 19),
      );
      expect(
        parseFeedDate('Wed, 9 Dec 2026 01:10:17 +0530'),
        DateTime.utc(2026, 12, 8, 19, 40, 17),
      );
      expect(
        parseFeedDate('Tue, 08 Dec 2026 17:47:05 GMT'),
        DateTime.utc(2026, 12, 8, 17, 47, 5),
      );
      expect(
        parseFeedDate('08 Dec 2026 09:00 EST'),
        DateTime.utc(2026, 12, 8, 14),
      );
    });

    test('reads ISO 8601 dates', () {
      expect(
        parseFeedDate('2026-12-08T14:23:46-05:00'),
        DateTime.utc(2026, 12, 8, 19, 23, 46),
      );
      expect(
        parseFeedDate('2026-12-08T18:16:00Z'),
        DateTime.utc(2026, 12, 8, 18, 16),
      );
    });

    test('gives null for anything else', () {
      expect(parseFeedDate(null), isNull);
      expect(parseFeedDate(''), isNull);
      expect(parseFeedDate('yesterday'), isNull);
    });
  });

  test('timeAgo says how long ago, shortly', () {
    final now = DateTime(2026, 12, 9, 12);
    expect(
      timeAgo(now.subtract(const Duration(seconds: 20)), now: now),
      'Just now',
    );
    expect(
      timeAgo(now.subtract(const Duration(minutes: 5)), now: now),
      '5 min ago',
    );
    expect(
      timeAgo(now.subtract(const Duration(hours: 3)), now: now),
      '3 h ago',
    );
    expect(
      timeAgo(now.subtract(const Duration(hours: 30)), now: now),
      'Yesterday',
    );
    expect(
      timeAgo(now.subtract(const Duration(days: 4)), now: now),
      '4 days ago',
    );
    expect(timeAgo(DateTime(2026, 11, 2, 12), now: now), '2 Nov');
    expect(timeAgo(DateTime(2025, 11, 2, 12), now: now), '2 Nov 2025');
    expect(timeAgo(null, now: now), '');
  });

  group('html text', () {
    test('plainText decodes entities, drops tags and keeps words apart', () {
      expect(
        plainText('<p>One&nbsp;&amp; two</p><p>three</p>'),
        'One & two three',
      );
      expect(plainText('Plain   text\n here'), 'Plain text here');
      expect(plainText('<script>x()</script>Shown'), 'Shown');
    });

    test('shorten cuts at a word', () {
      expect(shorten('short', 10), 'short');
      expect(shorten('one two three four five', 12), 'one two…');
    });

    test('firstImageIn finds the first picture', () {
      expect(
        firstImageIn('<p>x</p><img alt="" src="https://a.example/p.jpg">'),
        'https://a.example/p.jpg',
      );
      expect(firstImageIn('<p>none</p>'), isNull);
    });
  });

  group('extractArticle', () {
    test('takes the story from the page and leaves the rest', () {
      final paragraphs = [
        for (var n = 1; n <= 4; n++)
          '<p>Paragraph $n is a full sentence about the news of the day, long enough to keep.</p>',
      ].join();
      final page =
          '''<html><body>
        <header><p>Site header text that should not be part of the story at all.</p></header>
        <nav><p>Menu, links and more links that are not the story.</p></nav>
        <article><h2>What happened</h2>$paragraphs<p>Advertisement</p></article>
        <footer><p>Copyright 2026. All rights reserved by the publisher of this page.</p></footer>
      </body></html>''';
      final blocks = extractArticle(page);
      expect(
        blocks.first,
        const ArticleBlock('What happened', isHeading: true),
      );
      expect(blocks.where((b) => !b.isHeading), hasLength(4));
      expect(blocks.any((b) => b.text.contains('Advertisement')), isFalse);
      expect(blocks.any((b) => b.text.contains('Copyright')), isFalse);
    });

    test('prefers the text the page gives search engines', () {
      final body = List.filled(
        12,
        'The council approved the plan on Tuesday after a long debate.',
      ).join(' ');
      final page =
          '''<html><head><script type="application/ld+json">
          {"@context":"https://schema.org","@graph":[{"@type":"NewsArticle","articleBody":"$body"}]}
          </script></head><body><p>Teaser only.</p></body></html>''';
      final blocks = extractArticle(page);
      expect(blocks.length, greaterThan(1));
      expect(blocks.first.text, startsWith('The council approved the plan'));
    });

    test('gives nothing when there is no story to tell apart', () {
      expect(
        extractArticle('<html><body><p>Subscribe now.</p></body></html>'),
        isEmpty,
      );
    });
  });

  test('readingMinutesOf needs a story, not a summary', () {
    expect(readingMinutesOf([const ArticleBlock('Just a few words.')]), isNull);
    final long = ArticleBlock(List.filled(460, 'word').join(' '));
    expect(readingMinutesOf([long]), 2);
  });
}
