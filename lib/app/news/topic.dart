/// What a story is about. Each news source has a feed for some of these.
enum Topic {
  top('Top stories'),
  world('World'),
  india('India'),
  business('Business'),
  technology('Technology'),
  science('Science'),
  health('Health'),
  sports('Sports'),
  entertainment('Entertainment');

  const Topic(this.label);

  /// The name shown to people.
  final String label;

  /// The topic named [name], if there is one.
  static Topic? byName(String? name) {
    for (final topic in values) {
      if (topic.name == name) return topic;
    }
    return null;
  }
}

/// One page of the home screen: everything from the topics someone follows,
/// or one topic.
final class HomeSection {
  const HomeSection.forYou() : topic = null;

  const HomeSection.topic(Topic this.topic);

  /// The topic shown, or null for "For you".
  final Topic? topic;

  bool get isForYou => topic == null;

  String get label => topic?.label ?? 'For you';

  @override
  bool operator ==(Object other) =>
      other is HomeSection && other.topic == topic;

  @override
  int get hashCode => topic.hashCode;

  @override
  String toString() => 'HomeSection($label)';
}
