import 'package:news_online/app/news/topic.dart';

/// A publisher and its free public RSS or Atom feeds, one per topic.
final class NewsSource {
  const NewsSource({
    required this.id,
    required this.name,
    required this.homepage,
    required this.color,
    required this.feeds,
    this.browserReadable = false,
    this.upgradeImage,
  });

  final String id;
  final String name;
  final String homepage;

  /// The source's badge colour, as 0xAARRGGBB.
  final int color;

  /// The feed for each topic the source covers.
  final Map<Topic, String> feeds;

  /// Whether the publisher lets web pages on other sites read its feeds
  /// (CORS). The web build can only use sources that do.
  final bool browserReadable;

  /// Turns a feed's small thumbnail address into a bigger picture's, for
  /// sources that offer one.
  final String Function(String url)? upgradeImage;

  /// The source's [Feed] for [topic], if it has one.
  Feed? feedFor(Topic topic) {
    final url = feeds[topic];
    return url == null ? null : Feed(source: this, topic: topic, url: url);
  }

  @override
  bool operator ==(Object other) => other is NewsSource && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'NewsSource($id)';
}

/// One feed: a source's stories on one topic.
final class Feed {
  const Feed({required this.source, required this.topic, required this.url});

  final NewsSource source;
  final Topic topic;
  final String url;

  @override
  bool operator ==(Object other) => other is Feed && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'Feed(${source.id} ${topic.name})';
}
