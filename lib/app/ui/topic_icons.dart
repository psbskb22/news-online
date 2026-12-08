import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/topic.dart';

/// The icon shown with [topic].
IconData topicIcon(Topic topic) => switch (topic) {
  Topic.top => Icons.local_fire_department_outlined,
  Topic.world => Icons.public,
  Topic.india => Icons.flag_outlined,
  Topic.business => Icons.trending_up,
  Topic.technology => Icons.memory,
  Topic.science => Icons.science_outlined,
  Topic.health => Icons.favorite_border,
  Topic.sports => Icons.sports_cricket_outlined,
  Topic.entertainment => Icons.movie_outlined,
};

/// The icon shown with [section].
IconData sectionIcon(HomeSection section) => section.topic == null
    ? Icons.auto_awesome_outlined
    : topicIcon(section.topic!);
