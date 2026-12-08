import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/html_text.dart';

/// Parts of a page that are never the story.
const _clutter =
    'script, style, noscript, nav, header, footer, aside, form, iframe, svg, '
    'button, figure, [role="navigation"], [role="banner"], '
    '[role="complementary"], [aria-hidden="true"], [hidden]';

/// Where pages usually keep the story, best first.
const _storySelectors = [
  '[itemprop="articleBody"]',
  'article [data-component="text-block"]',
  'article',
  '[role="main"]',
  'main',
];

/// Paragraphs that are about the site, not the story.
final _noise = RegExp(
  r'^(advertisement|sponsored|subscribe|sign up|log in|share this|read more|'
  r'also read|follow us|download the|click here|copyright|all rights reserved|'
  r'this article (was|is)|image:|photo:|watch:)',
  caseSensitive: false,
);

/// The story on an article's web page, as paragraphs and headings, or an
/// empty list when no story can be told apart from the rest of the page.
///
/// Looks first for the text pages give search engines (JSON-LD
/// `articleBody`), then for the element holding the most paragraph text.
List<ArticleBlock> extractArticle(String page) {
  final document = html_parser.parse(page);
  final fromData = _fromStructuredData(document);
  if (_enough(fromData)) return fromData;

  for (final element in document.querySelectorAll(_clutter)) {
    element.remove();
  }
  dom.Element? best;
  var bestScore = 0;
  for (final selector in _storySelectors) {
    for (final element in document.querySelectorAll(selector)) {
      final score = _paragraphText(element);
      if (score > bestScore) {
        best = element;
        bestScore = score;
      }
    }
    if (bestScore > 600) break;
  }
  // No marked-up story: the element with the most text in its own
  // paragraphs.
  if (bestScore < 600) {
    for (final paragraph in document.querySelectorAll('p')) {
      final parent = paragraph.parent;
      if (parent == null) continue;
      final score = _paragraphText(parent, ownOnly: true);
      if (score > bestScore) {
        best = parent;
        bestScore = score;
      }
    }
  }
  if (best == null) return const [];
  final blocks = [
    for (final block in blocksOf([best]))
      if (_keep(block)) block,
  ];
  return _enough(blocks) ? blocks : const [];
}

bool _keep(ArticleBlock block) {
  if (_noise.hasMatch(block.text)) return false;
  if (block.isHeading) return block.text.length > 3;
  // Short lines without a full stop are usually captions, bylines or links.
  return block.text.length >= 60 || RegExp(r'[.!?"”]$').hasMatch(block.text);
}

bool _enough(List<ArticleBlock> blocks) {
  final paragraphs = blocks.where((block) => !block.isHeading);
  final length = paragraphs.fold(0, (sum, block) => sum + block.text.length);
  return paragraphs.length >= 2 && length >= 300;
}

int _paragraphText(dom.Element element, {bool ownOnly = false}) {
  final paragraphs = ownOnly
      ? element.children.where((child) => child.localName == 'p')
      : element.querySelectorAll('p');
  var length = 0;
  for (final paragraph in paragraphs) {
    final text = collapseSpaces(paragraph.text);
    if (text.length >= 40) length += text.length;
  }
  return length;
}

List<ArticleBlock> _fromStructuredData(dom.Document document) {
  for (final script in document.querySelectorAll(
    'script[type="application/ld+json"]',
  )) {
    final Object? json;
    try {
      json = jsonDecode(script.text);
    } on FormatException {
      continue;
    }
    final body = _articleBody(json);
    if (body == null) continue;
    final text = body.contains('<') ? body : body.replaceAll('\n', '\n\n');
    final blocks = text.contains('<')
        ? htmlToBlocks(text)
        : [
            for (final part in text.split(RegExp(r'\n\s*\n')))
              if (collapseSpaces(part).isNotEmpty)
                ArticleBlock(collapseSpaces(plainText(part))),
          ];
    return _splitLongParagraphs(blocks);
  }
  return const [];
}

String? _articleBody(Object? json) {
  if (json is List) {
    for (final item in json) {
      final body = _articleBody(item);
      if (body != null) return body;
    }
  } else if (json is Map) {
    final body = json['articleBody'];
    if (body is String && body.trim().length > 200) return body;
    for (final key in ['@graph', 'mainEntity', 'mainEntityOfPage']) {
      final inner = _articleBody(json[key]);
      if (inner != null) return inner;
    }
  }
  return null;
}

/// Some sites give the whole story as one paragraph; split it every few
/// sentences so it reads like one.
List<ArticleBlock> _splitLongParagraphs(List<ArticleBlock> blocks) => [
  for (final block in blocks)
    if (block.text.length < 600 || block.isHeading)
      block
    else
      ..._sentenceGroups(block.text),
];

Iterable<ArticleBlock> _sentenceGroups(String text) sync* {
  final sentences = RegExp(r'[^.!?]+[.!?]+["”’]?\s*').allMatches(text);
  final buffer = StringBuffer();
  var count = 0;
  var consumed = 0;
  for (final sentence in sentences) {
    buffer.write(sentence.group(0));
    consumed = sentence.end;
    count++;
    if (count == 3) {
      yield ArticleBlock(buffer.toString().trim());
      buffer.clear();
      count = 0;
    }
  }
  buffer.write(text.substring(consumed));
  final rest = buffer.toString().trim();
  if (rest.isNotEmpty) yield ArticleBlock(rest);
}
