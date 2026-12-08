import 'dart:async';

import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/dates.dart';
import 'package:news_online/app/news/news_client.dart';
import 'package:news_online/app/state/feed_store.dart';
import 'package:news_online/app/ui/article_actions.dart';
import 'package:news_online/app/ui/widgets/article_tiles.dart';
import 'package:news_online/app/ui/widgets/messages.dart';

/// Width at which stories are shown as a grid of cards.
const gridBreakpoint = 720.0;

/// One home-screen section's stories: top stories in a carousel, then the
/// latest as a list (or a grid on wide screens). Pull to refresh; more
/// stories load as the end comes near.
class SectionFeed extends StatefulWidget {
  const SectionFeed({super.key, required this.feed, this.onOpenSettings});

  final TopicFeed feed;

  /// Opens Settings, for when every source of a section is turned off.
  final VoidCallback? onOpenSettings;

  @override
  State<SectionFeed> createState() => _SectionFeedState();
}

class _SectionFeedState extends State<SectionFeed> {
  final _scroll = ScrollController();

  TopicFeed get feed => widget.feed;

  @override
  void initState() {
    super.initState();
    unawaited(feed.ensureLoaded());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Loads the next feeds when the end is near, or when the stories don't
  /// fill the screen.
  void _checkEnd() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 900) unawaited(feed.loadMore());
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<FeedState>(
      signal: feed.state,
      builder: (context, state, _) => switch (state.status) {
        FeedStatus.idle || FeedStatus.loading => const _LoadingList(),
        FeedStatus.failed => _failure(state),
        FeedStatus.ready when state.articles.isEmpty => MessageView(
          icon: Icons.inbox_outlined,
          title: 'No stories here',
          message: state.failedSources.isEmpty
              ? 'Every source for this topic is turned off. Turn some on in Settings.'
              : "The sources for this topic didn't send any stories. Pull down to try again.",
          actionLabel: state.failedSources.isEmpty
              ? 'Open Settings'
              : 'Try again',
          onAction: state.failedSources.isEmpty
              ? widget.onOpenSettings
              : () => unawaited(feed.refresh()),
        ),
        FeedStatus.ready => _stories(context, state),
      },
    );
  }

  Widget _failure(FeedState state) {
    final offline = state.failure == FetchFailure.network;
    return MessageView(
      icon: offline ? Icons.wifi_off_rounded : Icons.cloud_off_outlined,
      title: offline ? "You're offline" : "Couldn't load stories",
      message: offline
          ? 'Connect to the internet to get the latest stories. Saved stories are in Saved.'
          : "The news sources didn't answer properly. Try again in a moment.",
      actionLabel: 'Try again',
      onAction: () => unawaited(feed.refresh()),
    );
  }

  Widget _stories(BuildContext context, FeedState state) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkEnd();
    });
    final articles = state.articles;
    // The carousel: the first stories with pictures, among the newest.
    final heroes = articles.length >= 8
        ? articles.take(12).where((a) => a.imageUrl != null).take(5).toList()
        : const <Article>[];
    final rest = [
      for (final article in articles)
        if (!heroes.contains(article)) article,
    ];
    return RefreshIndicator(
      onRefresh: feed.refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.extentAfter < 900) {
            unawaited(feed.loadMore());
          }
          return false;
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= gridBreakpoint;
            return CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (state.offline)
                  const SliverToBoxAdapter(
                    child: NoticeBanner(
                      icon: Icons.wifi_off_rounded,
                      text: "You're offline. Showing stories from your last visit.",
                    ),
                  )
                else if (state.failedSources.isNotEmpty)
                  SliverToBoxAdapter(
                    child: NoticeBanner(
                      icon: Icons.info_outline,
                      text:
                          "Couldn't reach ${_names(state.failedSources)} just now.",
                    ),
                  ),
                if (heroes.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _Carousel(heroes: heroes, wide: wide),
                  ),
                SliverToBoxAdapter(
                  child: SectionTitle(
                    'Latest',
                    trailing: state.updated == null
                        ? null
                        : Text(
                            'Updated ${timeAgo(state.updated).toLowerCase()}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                  ),
                ),
                if (wide)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 420,
                            mainAxisExtent: 360,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                          ),
                      itemCount: rest.length,
                      itemBuilder: (context, index) =>
                          ArticleCard(article: rest[index]),
                    ),
                  )
                else
                  SliverList.separated(
                    itemCount: rest.length,
                    itemBuilder: (context, index) =>
                        ArticleTile(article: rest[index]),
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                  ),
                SliverToBoxAdapter(child: _Footer(state: state)),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _names(Set<String> names) {
    final list = names.toList();
    if (list.length == 1) return list.first;
    if (list.length == 2) return '${list[0]} and ${list[1]}';
    return '${list.take(2).join(', ')} and ${list.length - 2} more';
  }
}

class _Carousel extends StatelessWidget {
  const _Carousel({required this.heroes, required this.wide});

  final List<Article> heroes;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Top stories'),
        SizedBox(
          height: wide ? 300 : 236,
          child: CarouselView(
            itemExtent: wide ? 460 : width * 0.86,
            shrinkExtent: 200,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            itemSnapping: true,
            onTap: (index) => openArticle(context, heroes[index]),
            children: [
              for (final article in heroes) HeroStory(article: article),
            ],
          ),
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.state});

  final FeedState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // More to come, not loading yet: room for the spinner, without one
    // spinning out of sight.
    if (state.hasMore && !state.loadingMore) {
      return const SizedBox(height: 76);
    }
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              semanticsLabel: 'Loading more stories',
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: Column(
        children: [
          Icon(Icons.check_circle_outline, color: theme.colorScheme.primary),
          const SizedBox(height: 8),
          Text("You're all caught up", style: theme.textTheme.titleSmall),
          Text(
            'Pull down for the newest stories.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading stories',
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 6,
        itemBuilder: (context, index) => const ArticleTileSkeleton(),
      ),
    );
  }
}
