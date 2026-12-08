import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/topic.dart';
import 'package:news_online/app/state/feed_store.dart';
import 'package:news_online/app/state/settings.dart';
import 'package:news_online/app/ui/section_feed.dart';
import 'package:news_online/app/ui/topic_icons.dart';

/// The home screen: a row of sections ("For you" and every topic) and the
/// stories of the one picked.
class HomePage extends StatelessWidget {
  const HomePage({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final feeds = JustDi.get<FeedStore>();
    final settings = JustDi.get<AppSettings>();
    return SignalBuilder2<HomeSection, List<Topic>>(
      signal1: feeds.selected,
      signal2: settings.followedTopics,
      builder: (context, selected, _, _) {
        return Scaffold(
          appBar: AppBar(
            title: const _Masthead(),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: _SectionChips(
                sections: feeds.sections,
                selected: selected,
                onSelected: (section) => feeds.selected.value = section,
              ),
            ),
          ),
          body: SectionFeed(
            key: ValueKey(selected),
            feed: feeds.feedOf(selected),
            onOpenSettings: onOpenSettings,
          ),
        );
      },
    );
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      label: 'News Online',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.newspaper, size: 20, color: scheme.onPrimary),
          ),
          const SizedBox(width: 10),
          const Text('News Online'),
        ],
      ),
    );
  }
}

class _SectionChips extends StatelessWidget {
  const _SectionChips({
    required this.sections,
    required this.selected,
    required this.onSelected,
  });

  final List<HomeSection> sections;
  final HomeSection selected;
  final ValueChanged<HomeSection> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        itemCount: sections.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final section = sections[index];
          final isSelected = section == selected;
          // The chip's own context, to bring this chip into view.
          return Builder(
            builder: (chipContext) => ChoiceChip(
              avatar: Icon(sectionIcon(section), size: 18),
              label: Text(section.label),
              selected: isSelected,
              onSelected: (_) {
                onSelected(section);
                // A chip picked at the edge comes to the middle of the row.
                unawaited(
                  Scrollable.ensureVisible(
                    chipContext,
                    alignment: 0.5,
                    duration: MediaQuery.disableAnimationsOf(chipContext)
                        ? Duration.zero
                        : const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
