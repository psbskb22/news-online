import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/ui/widgets/article_tiles.dart';
import 'package:news_online/app/ui/widgets/messages.dart';

/// The stories someone saved. Swipe one away to forget it.
class SavedPage extends StatelessWidget {
  const SavedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final bookmarks = JustDi.get<Bookmarks>();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved')),
      body: SignalBuilder<List<SavedArticle>>(
        signal: bookmarks.saved,
        builder: (context, saved, _) {
          if (saved.isEmpty) {
            return const MessageView(
              icon: Icons.bookmark_border,
              title: 'Nothing saved yet',
              message:
                  'Tap the bookmark on a story to keep it here. '
                  'Saved stories you have opened can be read offline.',
            );
          }
          final offline = saved.where((item) => item.readableOffline).length;
          return ListView.separated(
            itemCount: saved.length + 1,
            separatorBuilder: (context, index) => index == 0
                ? const SizedBox.shrink()
                : const Divider(height: 1, indent: 16, endIndent: 16),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    '${saved.length} saved · $offline readable offline',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              }
              final item = saved[index - 1];
              return Dismissible(
                key: ValueKey(item.article.url),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: AlignmentDirectional.centerEnd,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
                onDismissed: (_) {
                  unawaited(bookmarks.remove(item.article.url));
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: const Text('Removed from saved'),
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () => unawaited(
                            bookmarks.save(item.article, saved: item.saved),
                          ),
                        ),
                      ),
                    );
                },
                child: ArticleTile(
                  article: item.article,
                  badge: item.readableOffline ? const _OfflineBadge() : null,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _OfflineBadge extends StatelessWidget {
  const _OfflineBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(Icons.offline_pin_outlined, size: 16, color: scheme.primary),
          const SizedBox(width: 4),
          Text(
            'Available offline',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.primary),
          ),
        ],
      ),
    );
  }
}
