import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:news_online/app/news/article.dart';

const _blockTags = {
  'address', 'article', 'aside', 'blockquote', 'br', 'dd', 'div', 'dl', //
  'dt', 'figure', 'footer', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header',
  'hr', 'li', 'main', 'ol', 'p', 'pre', 'section', 'table', 'td', 'th',
  'tr', 'ul',
};

const _headingTags = {'h1', 'h2', 'h3', 'h4', 'h5', 'h6'};

/// Elements whose text is never part of a story.
const _skippedTags = {
  'audio', 'button', 'figcaption', 'form', 'iframe', 'img', 'input', //
  'nav', 'noscript', 'object', 'picture', 'script', 'select', 'style',
  'svg', 'template', 'textarea', 'video',
};

final _spaces = RegExp(r'\s+');

/// Lines feeds add after the story that aren't part of it.
final _boilerplate = RegExp(
  r'^(continue reading\.*|read more\.*|read full story|the post .* appeared first on .*|advertisement|click here.*|follow us on .*|also read:?.*)$',
  caseSensitive: false,
);

/// [text] with its runs of white space made single spaces, and trimmed.
String collapseSpaces(String text) =>
    text.replaceAll(' ', ' ').replaceAll(_spaces, ' ').trim();

/// The text of [markup], which may be HTML or plain text with entities, as
/// one line: tags removed, entities decoded, blocks separated by spaces.
String plainText(String markup) {
  if (markup.isEmpty) return '';
  if (!markup.contains('<') && !markup.contains('&')) {
    return collapseSpaces(markup);
  }
  final buffer = StringBuffer();
  void walk(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.data);
    } else if (node is dom.Element) {
      final tag = node.localName;
      if (_skippedTags.contains(tag)) return;
      final block = _blockTags.contains(tag);
      if (block) buffer.write(' ');
      node.nodes.forEach(walk);
      if (block) buffer.write(' ');
    } else {
      node.nodes.forEach(walk);
    }
  }

  html_parser.parseFragment(markup).nodes.forEach(walk);
  return collapseSpaces(buffer.toString());
}

/// The paragraphs and headings of an HTML fragment, such as a feed item's
/// full content.
List<ArticleBlock> htmlToBlocks(String markup) {
  if (markup.trim().isEmpty) return const [];
  return blocksOf(html_parser.parseFragment(markup).nodes);
}

/// The paragraphs and headings under [nodes], in document order.
List<ArticleBlock> blocksOf(Iterable<dom.Node> nodes) {
  final blocks = <ArticleBlock>[];
  final buffer = StringBuffer();

  void flush({bool heading = false}) {
    final text = collapseSpaces(buffer.toString());
    buffer.clear();
    if (text.isEmpty || _boilerplate.hasMatch(text)) return;
    blocks.add(ArticleBlock(text, isHeading: heading && text.length < 160));
  }

  void walk(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.data);
      return;
    }
    if (node is! dom.Element) {
      node.nodes.forEach(walk);
      return;
    }
    final tag = node.localName;
    if (_skippedTags.contains(tag)) return;
    if (_headingTags.contains(tag)) {
      flush();
      node.nodes.forEach(walk);
      flush(heading: true);
    } else if (tag == 'br') {
      // One <br> is a line break inside a paragraph; two end it.
      final next = node.nextElementSibling;
      if (next != null && next.localName == 'br') {
        flush();
      } else {
        buffer.write(' ');
      }
    } else if (_blockTags.contains(tag)) {
      flush();
      node.nodes.forEach(walk);
      flush();
    } else {
      node.nodes.forEach(walk);
    }
  }

  nodes.forEach(walk);
  flush();
  return blocks;
}

/// [text] cut to at most about [max] characters at a word boundary, with an
/// ellipsis when anything was cut.
String shorten(String text, int max) {
  if (text.length <= max) return text;
  var cut = text.lastIndexOf(' ', max);
  if (cut < max * 0.5) cut = max;
  return '${text.substring(0, cut).trimRight()}…';
}

/// The first image address in an HTML fragment, if any.
String? firstImageIn(String markup) {
  if (!markup.contains('<img')) return null;
  final match = RegExp(
    r'''<img[^>]+src\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  ).firstMatch(markup);
  return match?.group(1);
}
