import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/catalog.dart';
import 'package:news_online/app/news/dates.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/ui/article_actions.dart';
import 'package:news_online/app/ui/widgets/news_image.dart';

/// A source's initial in its colour, and its name.
class SourceLine extends StatelessWidget {
  const SourceLine({super.key, required this.article, this.light = false});

  final Article article;

  /// White text, for use over a picture.
  final bool light;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color(sourceById(article.sourceId)?.color ?? 0xFF607D8B);
    final name = article.sourceName;
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
              textScaler: TextScaler.noScaling,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: light ? Colors.white : theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

/// The bookmark button and the "more" menu of a story.
class ArticleActionsRow extends StatelessWidget {
  const ArticleActionsRow({super.key, required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final bookmarks = JustDi.get<Bookmarks>();
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SignalBuilder<List<SavedArticle>>(
          signal: bookmarks.saved,
          builder: (context, _, _) {
            final saved = bookmarks.isSaved(article.url);
            return IconButton(
              tooltip: saved ? 'Remove from saved' : 'Save for later',
              isSelected: saved,
              icon: const Icon(Icons.bookmark_border),
              selectedIcon: Icon(Icons.bookmark, color: scheme.primary),
              onPressed: () => unawaited(toggleSaved(context, article)),
            );
          },
        ),
        IconButton(
          tooltip: 'Share',
          icon: const Icon(Icons.share_outlined),
          onPressed: () => unawaited(shareArticle(context, article)),
        ),
      ],
    );
  }
}

/// The time and source of a story, small.
String metaText(Article article) {
  final parts = [
    timeAgo(article.published),
    if (article.topic != null) article.topic!.label,
  ].where((part) => part.isNotEmpty);
  return parts.join(' · ');
}

/// What a screen reader says for a story in a list.
String storyLabel(Article article, {required bool read}) {
  final when = timeAgo(article.published);
  return [
    article.title,
    article.sourceName,
    if (when.isNotEmpty) when,
    if (read) 'read',
  ].join(', ');
}

/// A story in a list: source, headline, time and actions, with a square
/// picture beside them. Stories already read have a quieter headline.
class ArticleTile extends StatelessWidget {
  const ArticleTile({
    super.key,
    required this.article,
    this.showSummary = false,
    this.badge,
  });

  final Article article;
  final bool showSummary;

  /// A label under the headline, such as "Available offline".
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final history = JustDi.get<ReadHistory>();
    return SignalBuilder<Set<String>>(
      signal: history.read,
      builder: (context, read, _) {
        final isRead = read.contains(article.url);
        return InkWell(
          onTap: () => openArticle(context, article),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        label: storyLabel(article, read: isRead),
                        button: true,
                        excludeSemantics: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SourceLine(article: article),
                            const SizedBox(height: 6),
                            Text(
                              article.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: isRead
                                    ? scheme.onSurfaceVariant
                                    : scheme.onSurface,
                              ),
                            ),
                            if (showSummary && article.summary.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                article.summary,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      ?badge,
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              metaText(article),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          ArticleActionsRow(article: article),
                        ],
                      ),
                    ],
                  ),
                ),
                if (article.imageUrl != null) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: SizedBox.square(
                      dimension: 92,
                      child: NewsImage(
                        url: article.imageUrl,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A story as a card in a grid: picture on top, then source, headline,
/// summary, time and actions.
class ArticleCard extends StatelessWidget {
  const ArticleCard({super.key, required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: () => openArticle(context, article),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 170, child: NewsImage(url: article.imageUrl)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Semantics(
                  label: storyLabel(
                    article,
                    read: JustDi.get<ReadHistory>().isRead(article.url),
                  ),
                  button: true,
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SourceLine(article: article),
                      const SizedBox(height: 6),
                      Text(
                        article.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Text(
                          article.summary,
                          maxLines: 3,
                          overflow: TextOverflow.fade,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      metaText(article),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ArticleActionsRow(article: article),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A top story in the carousel: the picture, with the headline over it.
class HeroStory extends StatelessWidget {
  const HeroStory({super.key, required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: storyLabel(article, read: false),
      excludeSemantics: true,
      child: Stack(
        fit: StackFit.expand,
        children: [
          NewsImage(url: article.imageUrl),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.3, 1],
                colors: [Colors.transparent, Color(0xE6000000)],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SourceLine(article: article, light: true),
                const SizedBox(height: 6),
                Text(
                  article.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  timeAgo(article.published),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A grey stand-in for a story tile while stories load.
class ArticleTileSkeleton extends StatelessWidget {
  const ArticleTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 90, height: 12, radius: 6),
                SizedBox(height: 10),
                Skeleton(height: 16, radius: 6),
                SizedBox(height: 6),
                Skeleton(height: 16, radius: 6),
                SizedBox(height: 6),
                Skeleton(width: 160, height: 16, radius: 6),
              ],
            ),
          ),
          SizedBox(width: 16),
          Skeleton(width: 92, height: 92, radius: 12),
        ],
      ),
    );
  }
}
