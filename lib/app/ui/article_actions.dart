import 'dart:async';

import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/di.dart';
import 'package:news_online/app/news/article.dart';
import 'package:news_online/app/platform/link_actions.dart';
import 'package:news_online/app/state/library.dart';
import 'package:news_online/app/ui/reader_page.dart';

/// Tells the widgets below whether stories open in a pane beside the list
/// (wide screens) rather than on a page of their own.
class ReaderPaneScope extends InheritedWidget {
  const ReaderPaneScope({
    super.key,
    required this.active,
    required super.child,
  });

  final bool active;

  static bool isActive(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReaderPaneScope>()?.active ??
      false;

  @override
  bool updateShouldNotify(ReaderPaneScope oldWidget) =>
      oldWidget.active != active;
}

/// Opens [article] in the reader: in the pane beside the list on wide
/// screens, on its own page otherwise.
void openArticle(BuildContext context, Article article) {
  unawaited(JustDi.get<ReadHistory>().markRead(article.url));
  if (ReaderPaneScope.isActive(context)) {
    JustDi.get<ReaderSelection>().article.value = article;
    return;
  }
  unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReaderPage(article: article)),
    ),
  );
}

/// Saves [article], or forgets it, and says so with a way to undo.
Future<void> toggleSaved(BuildContext context, Article article) async {
  final bookmarks = JustDi.get<Bookmarks>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final saved = await bookmarks.toggle(article);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(saved ? 'Saved for later' : 'Removed from saved'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => unawaited(bookmarks.toggle(article)),
        ),
      ),
    );
}

/// Shares [article] with the system share sheet, or copies its link where
/// there is none.
Future<void> shareArticle(BuildContext context, Article article) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final result = await JustDi.get<LinkActions>().share(
    title: article.title,
    url: article.url,
  );
  final message = switch (result) {
    ShareResult.copied => 'Link copied',
    ShareResult.failed => "Couldn't share this story",
    ShareResult.shared || ShareResult.dismissed => null,
  };
  if (message != null) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Opens [article] on its publisher's site.
Future<void> openOriginal(BuildContext context, Article article) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final opened = await JustDi.get<LinkActions>().open(article.url);
  if (!opened) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text("Couldn't open the browser")),
      );
  }
}
