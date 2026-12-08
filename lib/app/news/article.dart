import 'package:news_online/app/news/topic.dart';

/// One story from a news feed.
///
/// [url] is the link to the story on the publisher's site and also its
/// identity: two articles with the same [url] are the same story.
final class Article {
  const Article({
    required this.url,
    required this.title,
    required this.sourceId,
    required this.sourceName,
    this.summary = '',
    this.content = const [],
    this.imageUrl,
    this.author,
    this.published,
    this.topic,
  });

  /// Reads an article written by [toJson]. Throws a [FormatException] when
  /// [json] isn't one.
  factory Article.fromJson(Map<String, Object?> json) {
    final url = json['url'];
    final title = json['title'];
    if (url is! String || title is! String) {
      throw const FormatException('Not an article');
    }
    final content = json['content'];
    final published = json['published'];
    return Article(
      url: url,
      title: title,
      sourceId: json['sourceId'] as String? ?? '',
      sourceName: json['sourceName'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      content: [
        if (content is List)
          for (final block in content)
            if (block is Map<String, Object?>) ArticleBlock.fromJson(block),
      ],
      imageUrl: json['imageUrl'] as String?,
      author: json['author'] as String?,
      published: published is String ? DateTime.tryParse(published) : null,
      topic: Topic.byName(json['topic'] as String?),
    );
  }

  final String url;
  final String title;

  /// The id of the [NewsSource] it came from.
  final String sourceId;

  /// Who published it, as shown to people.
  final String sourceName;

  /// A short plain-text summary; may be empty.
  final String summary;

  /// The story's text, when the feed or the page gave it; often empty.
  final List<ArticleBlock> content;

  final String? imageUrl;
  final String? author;

  /// When it was published, in UTC.
  final DateTime? published;

  /// The topic of the feed it came from.
  final Topic? topic;

  String get id => url;

  bool get hasContent => content.isNotEmpty;

  /// Minutes it takes to read [content], at about 230 words a minute, or
  /// null when there's too little of it to say.
  int? get readingMinutes => readingMinutesOf(content);

  Article copyWith({List<ArticleBlock>? content, Topic? topic}) => Article(
    url: url,
    title: title,
    sourceId: sourceId,
    sourceName: sourceName,
    summary: summary,
    content: content ?? this.content,
    imageUrl: imageUrl,
    author: author,
    published: published,
    topic: topic ?? this.topic,
  );

  Map<String, Object?> toJson() => {
    'url': url,
    'title': title,
    'sourceId': sourceId,
    'sourceName': sourceName,
    if (summary.isNotEmpty) 'summary': summary,
    if (content.isNotEmpty)
      'content': [for (final block in content) block.toJson()],
    'imageUrl': ?imageUrl,
    'author': ?author,
    'published': ?published?.toIso8601String(),
    'topic': ?topic?.name,
  };

  @override
  bool operator ==(Object other) => other is Article && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'Article($sourceName: $title)';
}

/// A paragraph or a heading of a story's text.
final class ArticleBlock {
  const ArticleBlock(this.text, {this.isHeading = false});

  factory ArticleBlock.fromJson(Map<String, Object?> json) => ArticleBlock(
    json['text'] as String? ?? '',
    isHeading: json['heading'] == true,
  );

  final String text;
  final bool isHeading;

  Map<String, Object?> toJson() => {
    'text': text,
    if (isHeading) 'heading': true,
  };

  @override
  bool operator ==(Object other) =>
      other is ArticleBlock &&
      other.text == text &&
      other.isHeading == isHeading;

  @override
  int get hashCode => Object.hash(text, isHeading);

  @override
  String toString() => isHeading ? '# $text' : text;
}

/// Minutes it takes to read [blocks], or null when they are under about
/// 150 words: a summary, not a story.
int? readingMinutesOf(List<ArticleBlock> blocks) {
  var words = 0;
  for (final block in blocks) {
    words += RegExp(r'\S+').allMatches(block.text).length;
  }
  if (words < 150) return null;
  return (words / 230).ceil();
}
