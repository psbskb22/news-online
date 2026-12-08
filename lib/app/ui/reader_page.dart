import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/di.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/news/dates.dart';
import 'package:news_online/app/news/news_repository.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/state/settings.dart';
import 'package:news_online/app/ui/article_actions.dart';
import 'package:news_online/app/ui/widgets/article_tiles.dart';
import 'package:news_online/app/ui/widgets/messages.dart';
import 'package:news_online/app/ui/widgets/news_image.dart';

/// A story on a page of its own.
class ReaderPage extends StatelessWidget {
  const ReaderPage({super.key, required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: ReaderView(article: article));
}

/// The pane beside the list on wide screens: the story picked, or a hint.
class ReaderPane extends StatelessWidget {
  const ReaderPane({super.key});

  @override
  Widget build(BuildContext context) {
    final selection = JustDi.get<ReaderSelection>();
    return SignalBuilder<Article?>(
      signal: selection.article,
      builder: (context, article, _) => article == null
          ? const MessageView(
              icon: Icons.chrome_reader_mode_outlined,
              title: 'Pick a story',
              message: 'The story you open shows here, beside the list.',
            )
          : ReaderView(
              key: ValueKey(article.url),
              article: article,
              onClose: () => selection.article.value = null,
            ),
    );
  }
}

/// A story laid out for reading: picture, headline, byline, then its text
/// at the size someone picked.
///
/// The text comes from the feed when it has it, from the saved copy, or (in
/// the app, not in browsers) from the story's page; otherwise the summary
/// shows with a link to the whole story.
class ReaderView extends StatefulWidget {
  const ReaderView({super.key, required this.article, this.onClose});

  final Article article;

  /// Closes the reader pane; null on a page of its own, which has a back
  /// button instead.
  final VoidCallback? onClose;

  @override
  State<ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<ReaderView> {
  final _repository = JustDi.get<NewsRepository>();
  final _bookmarks = JustDi.get<Bookmarks>();
  late Article _article = _bookmarks.find(widget.article.url) ?? widget.article;
  var _loadingText = false;

  @override
  void initState() {
    super.initState();
    unawaited(JustDi.get<ReadHistory>().markRead(_article.url));
    if (!_article.hasContent && _repository.canReadFullText) {
      unawaited(_loadText());
    }
  }

  Future<void> _loadText() async {
    setState(() => _loadingText = true);
    final content = await _repository.fullText(_article);
    if (!mounted) return;
    setState(() {
      _loadingText = false;
      if (content.isNotEmpty) _article = _article.copyWith(content: content);
    });
    // A saved story keeps its text, to read offline.
    await _bookmarks.attachContent(_article.url, content);
  }

  @override
  Widget build(BuildContext context) {
    final settings = JustDi.get<AppSettings>();
    final theme = Theme.of(context);
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          automaticallyImplyLeading: widget.onClose == null,
          leading: widget.onClose == null
              ? null
              : IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: widget.onClose,
                ),
          actions: [
            IconButton(
              tooltip: 'Text size',
              icon: const Icon(Icons.format_size),
              onPressed: () => _showTextSize(context, settings),
            ),
            SignalBuilder<List<SavedArticle>>(
              signal: _bookmarks.saved,
              builder: (context, _, _) {
                final saved = _bookmarks.isSaved(_article.url);
                return IconButton(
                  tooltip: saved ? 'Remove from saved' : 'Save for later',
                  isSelected: saved,
                  icon: const Icon(Icons.bookmark_border),
                  selectedIcon: Icon(
                    Icons.bookmark,
                    color: theme.colorScheme.primary,
                  ),
                  onPressed: () => unawaited(toggleSaved(context, _article)),
                );
              },
            ),
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => unawaited(shareArticle(context, _article)),
            ),
            IconButton(
              tooltip: 'Open in browser',
              icon: const Icon(Icons.open_in_browser),
              onPressed: () => unawaited(openOriginal(context, _article)),
            ),
            const SizedBox(width: 4),
          ],
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SignalBuilder<double>(
                signal: settings.readerScale,
                builder: (context, scale, _) =>
                    SelectionArea(child: _body(context, scale)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(BuildContext context, double scale) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final minutes = _article.readingMinutes;
    final meta = [
      timeAgo(_article.published),
      if (minutes != null) '$minutes min read',
    ].where((part) => part.isNotEmpty).join(' · ');
    final bodyStyle = text.bodyLarge!.copyWith(
      fontSize: text.bodyLarge!.fontSize! * 1.08 * scale,
      height: 1.65,
      color: scheme.onSurface,
    );
    final summaryRepeated =
        _article.content.isNotEmpty &&
        _article.content.first.text.startsWith(
          _article.summary.replaceAll('…', ''),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_article.imageUrl != null) ...[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: NewsImage(
                url: _article.imageUrl,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 20),
          ],
          SourceLine(article: _article),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            child: Text(
              _article.title,
              style: text.headlineMedium?.copyWith(
                fontSize: text.headlineMedium!.fontSize! * scale.clamp(1, 1.3),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_article.author != null)
            Text(
              'By ${_article.author}',
              style: text.labelLarge?.copyWith(color: scheme.onSurface),
            ),
          if (meta.isNotEmpty)
            Text(
              meta,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 20),
          if (_article.summary.isNotEmpty && !summaryRepeated) ...[
            Text(
              _article.summary,
              style: bodyStyle.copyWith(
                fontSize: bodyStyle.fontSize! * 1.06,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_loadingText)
            const _TextSkeleton()
          else if (_article.hasContent)
            for (final block in _article.content)
              Padding(
                padding: EdgeInsets.only(
                  bottom: 16 * scale,
                  top: block.isHeading ? 8 : 0,
                ),
                child: block.isHeading
                    ? Semantics(
                        header: true,
                        child: Text(
                          block.text,
                          style: text.titleLarge?.copyWith(
                            fontSize: text.titleLarge!.fontSize! * scale,
                          ),
                        ),
                      )
                    : Text(block.text, style: bodyStyle),
              )
          else
            _SummaryOnlyNote(article: _article),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: () => unawaited(openOriginal(context, _article)),
                icon: const Icon(Icons.open_in_new),
                label: Text('Read on ${_article.sourceName}'),
              ),
              OutlinedButton.icon(
                onPressed: () => unawaited(shareArticle(context, _article)),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showTextSize(BuildContext context, AppSettings settings) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: SignalBuilder<double>(
              signal: settings.readerScale,
              builder: (context, scale, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Text size',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Row(
                    children: [
                      const Icon(Icons.text_decrease, size: 18),
                      Expanded(
                        child: Slider(
                          value: scale,
                          min: minReaderScale,
                          max: maxReaderScale,
                          divisions: 15,
                          label: '${(scale * 100).round()}%',
                          semanticFormatterCallback: (value) =>
                              '${(value * 100).round()} percent',
                          onChanged: (value) =>
                              unawaited(settings.setReaderScale(value)),
                        ),
                      ),
                      const Icon(Icons.text_increase, size: 22),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryOnlyNote extends StatelessWidget {
  const _SummaryOnlyNote({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'This is the summary ${article.sourceName} shares in its feed. '
              'The whole story is on its site.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _TextSkeleton extends StatelessWidget {
  const _TextSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Getting the whole story',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var line = 0; line < 9; line++) ...const [
            Skeleton(height: 14, radius: 6),
            SizedBox(height: 10),
          ],
          const Skeleton(width: 180, height: 14, radius: 6),
        ],
      ),
    );
  }
}
