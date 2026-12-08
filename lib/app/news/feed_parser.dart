import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/dates.dart';
import 'package:news_online/app/news/html_text.dart';
import 'package:news_online/app/news/news_source.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:xml/xml.dart';

const _mediaNamespace = 'http://search.yahoo.com/mrss/';

/// Longest summary kept, in characters.
const summaryLength = 400;

/// Reads an RSS 2.0, RSS 1.0 (RDF) or Atom feed from [source] into
/// articles, in the feed's order. Items without a title or a link are left
/// out. Throws a [FormatException] when [body] isn't a feed.
List<Article> parseFeed(
  String body, {
  required NewsSource source,
  Topic? topic,
}) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(body.trimLeft());
  } on XmlException catch (error) {
    throw FormatException('Not a feed: ${error.message}');
  }
  final root = document.rootElement;
  final Iterable<XmlElement> items = switch (root.name.local) {
    'rss' => _children(_child(root, 'channel') ?? root, 'item'),
    'RDF' => _children(root, 'item'),
    'feed' => _children(root, 'entry'),
    _ => throw FormatException('Not a feed: <${root.name.qualified}>'),
  };
  final isAtom = root.name.local == 'feed';
  final articles = <Article>[];
  final seen = <String>{};
  for (final item in items) {
    final article = isAtom
        ? _readEntry(item, source, topic)
        : _readItem(item, source, topic);
    if (article != null && seen.add(dedupeKey(article.url))) {
      articles.add(article);
    }
  }
  return articles;
}

Article? _readItem(XmlElement item, NewsSource source, Topic? topic) {
  var title = plainText(_text(item, 'title'));
  // <atom:link> elements may come first and have no text.
  var link = _children(item, 'link')
      .map((element) => element.innerText.trim())
      .firstWhere((text) => text.isNotEmpty, orElse: () => '');
  if (link.isEmpty) {
    final guid = _child(item, 'guid');
    if (guid != null && guid.getAttribute('isPermaLink') != 'false') {
      link = guid.innerText.trim();
    }
  }
  if (title.isEmpty || !_isWebAddress(link) || title == '[Removed]') {
    return null;
  }
  final description = _text(item, 'description');
  final encoded = _text(item, 'encoded');
  var sourceName = source.name;
  // Google News: "Headline - Publisher", with the publisher in <source>.
  final publisher = _child(item, 'source')?.innerText.trim() ?? '';
  if (publisher.isNotEmpty) {
    sourceName = publisher;
    final suffix = ' - $publisher';
    if (title.endsWith(suffix)) {
      title = title.substring(0, title.length - suffix.length).trim();
    }
  }
  return _article(
    source: source,
    sourceName: sourceName,
    topic: topic,
    title: title,
    link: link,
    description: description,
    contentHtml: encoded,
    image: _imageOf(item) ?? firstImageIn(encoded) ?? firstImageIn(description),
    author: _text(item, 'creator').isNotEmpty
        ? _text(item, 'creator')
        : _text(item, 'author'),
    published:
        parseFeedDate(_text(item, 'pubDate')) ??
        parseFeedDate(_text(item, 'date')),
  );
}

Article? _readEntry(XmlElement entry, NewsSource source, Topic? topic) {
  final title = plainText(_text(entry, 'title'));
  String? link;
  String? enclosure;
  for (final element in _children(entry, 'link')) {
    final rel = element.getAttribute('rel') ?? 'alternate';
    final href = element.getAttribute('href');
    if (href == null) continue;
    if (rel == 'alternate') link ??= href.trim();
    if (rel == 'enclosure' &&
        (element.getAttribute('type') ?? '').startsWith('image/')) {
      enclosure ??= href.trim();
    }
  }
  if (title.isEmpty || link == null || !_isWebAddress(link)) return null;
  final summary = _text(entry, 'summary');
  final content = _text(entry, 'content');
  final author = _child(entry, 'author');
  return _article(
    source: source,
    sourceName: source.name,
    topic: topic,
    title: title,
    link: link,
    description: summary,
    contentHtml: content,
    image:
        _imageOf(entry) ??
        enclosure ??
        firstImageIn(content) ??
        firstImageIn(summary),
    author: author == null ? '' : _text(author, 'name'),
    published:
        parseFeedDate(_text(entry, 'published')) ??
        parseFeedDate(_text(entry, 'updated')),
  );
}

Article _article({
  required NewsSource source,
  required String sourceName,
  required Topic? topic,
  required String title,
  required String link,
  required String description,
  required String contentHtml,
  required String? image,
  required String author,
  required DateTime? published,
}) {
  var summary = plainText(description);
  // Some feeds repeat the headline, or the headline and publisher, as the
  // description.
  if (summary.startsWith(title)) summary = '';
  var content = htmlToBlocks(contentHtml);
  if (content.isEmpty && description.contains('<p')) {
    // A description in paragraphs is the start of the story itself.
    final blocks = htmlToBlocks(description);
    if (blocks.length > 1) content = blocks;
  }
  // Content that only repeats the summary adds nothing.
  if (content.length == 1 && plainText(content.first.text) == summary) {
    content = const [];
  }
  final url = cleanLink(link);
  final picture = image == null ? null : _absolute(image.trim(), url);
  return Article(
    url: url,
    title: title,
    sourceId: source.id,
    sourceName: sourceName,
    summary: shorten(summary, summaryLength),
    content: content,
    imageUrl: picture == null
        ? null
        : (source.upgradeImage?.call(picture) ?? picture),
    author: _person(author),
    published: published,
    topic: topic,
  );
}

/// The best picture among an item's Media RSS tags and enclosures: the
/// widest image, or the first when none says how wide it is.
String? _imageOf(XmlElement item) {
  String? best;
  var bestWidth = -1;
  void consider(XmlElement element) {
    final url = element.getAttribute('url')?.trim();
    if (url == null || url.isEmpty || !_looksLikeImage(url)) return;
    final medium = element.getAttribute('medium');
    final type = element.getAttribute('type') ?? '';
    if (medium != null && medium != 'image') return;
    if (type.isNotEmpty && !type.startsWith('image/')) return;
    final width = int.tryParse(element.getAttribute('width') ?? '') ?? 0;
    if (width > bestWidth) {
      best = url;
      bestWidth = width;
    }
  }

  for (final element in item.childElements) {
    final media = element.name.namespaceUri == _mediaNamespace;
    final local = element.name.local;
    if (media && (local == 'content' || local == 'thumbnail')) {
      consider(element);
    } else if (media && local == 'group') {
      for (final inner in element.childElements) {
        if (inner.name.local == 'content' || inner.name.local == 'thumbnail') {
          consider(inner);
        }
      }
    } else if (local == 'enclosure') {
      consider(element);
    }
  }
  return best;
}

bool _looksLikeImage(String url) {
  final path = (Uri.tryParse(url)?.path ?? url).toLowerCase();
  const notImages = ['.mp4', '.webm', '.m3u8', '.mov', '.mp3', '.m4a', '.pdf'];
  return !notImages.any(path.endsWith);
}

bool _isWebAddress(String link) =>
    link.startsWith('https://') || link.startsWith('http://');

String _absolute(String image, String page) {
  if (image.startsWith('//')) return 'https:$image';
  if (_isWebAddress(image)) return image;
  return Uri.parse(page).resolve(image).toString();
}

/// Query parameters feeds add to links to count clicks.
const _trackingParameters = {
  'at_medium', 'at_campaign', 'maca', 'traffic_source', 'cmp', 'ito', //
  'ref', 'rss', 'from', 'feed', 'source',
};

/// [link] without the click-counting parts feeds add to it.
String cleanLink(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null || !uri.hasScheme) return link.trim();
  final all = uri.queryParametersAll;
  final query = {
    for (final MapEntry(:key, :value) in all.entries)
      if (!key.startsWith('utm_') && !_trackingParameters.contains(key))
        key: value,
  };
  final fragment = uri.fragment.startsWith('publisher=') ? '' : uri.fragment;
  if (query.length == all.length && fragment == uri.fragment) {
    return uri.toString();
  }
  // Uri.replace can't take a query or fragment away, so build it again.
  return Uri(
    scheme: uri.scheme,
    userInfo: uri.userInfo.isEmpty ? null : uri.userInfo,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
    query: query.length == all.length ? uri.query : null,
    queryParameters: query.length == all.length || query.isEmpty ? null : query,
    fragment: fragment.isEmpty ? null : fragment,
  ).toString();
}

/// What makes two links the same story: host and path, ignoring "www.",
/// the query, the fragment and a trailing slash.
String dedupeKey(String link) {
  final uri = Uri.tryParse(link);
  if (uri == null) return link;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  var path = uri.path;
  if (path.endsWith('/')) path = path.substring(0, path.length - 1);
  // Google News links differ only in their query.
  if (host == 'news.google.com') return '$host$path?${uri.query}';
  return '$host$path';
}

/// An author's name as people write it: "KSHITIZ.BHARDWAJ" becomes
/// "Kshitiz Bhardwaj"; email addresses and empty names give null.
String? _person(String text) {
  var name = collapseSpaces(plainText(text));
  if (name.isEmpty || name.contains('@')) return null;
  name = name.replaceFirst(RegExp(r'^by\s+', caseSensitive: false), '');
  if (name == name.toUpperCase() && name.contains(RegExp('[A-Z]'))) {
    name = name
        .replaceAll('.', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => word[0] + word.substring(1).toLowerCase())
        .join(' ');
  }
  return name.length > 80 ? null : name;
}

XmlElement? _child(XmlElement parent, String local) {
  for (final element in parent.childElements) {
    if (element.name.local == local) return element;
  }
  return null;
}

Iterable<XmlElement> _children(XmlElement parent, String local) =>
    parent.childElements.where((element) => element.name.local == local);

/// The text of [parent]'s first child element named [local] (with any
/// prefix), or ''. Media RSS elements don't count: <media:title> is not the
/// item's title.
String _text(XmlElement parent, String local) {
  for (final element in parent.childElements) {
    if (element.name.local == local &&
        element.name.namespaceUri != _mediaNamespace) {
      return element.innerText;
    }
  }
  return '';
}
