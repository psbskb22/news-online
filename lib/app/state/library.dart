import 'dart:convert';
import 'dart:developer' as developer;

import 'package:just_signals/just_signals.dart';
import 'package:just_storage/just_storage.dart';
import 'package:news_online/app/news/article.dart';

/// A story someone saved, with when they saved it.
final class SavedArticle {
  const SavedArticle({required this.article, required this.saved});

  factory SavedArticle.fromJson(Map<String, Object?> json) => SavedArticle(
    article: Article.fromJson(json['article']! as Map<String, Object?>),
    saved:
        DateTime.tryParse(json['saved'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  final Article article;
  final DateTime saved;

  /// Whether the story's text is kept, so it reads without a connection.
  bool get readableOffline => article.hasContent;

  Map<String, Object?> toJson() => {
    'article': article.toJson(),
    'saved': saved.toIso8601String(),
  };
}

/// The stories someone saved, newest first, with their text when it is
/// known, so they can be read offline.
final class Bookmarks {
  Bookmarks({required this._storage, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const key = 'bookmarks';

  final JustKeyValueStorage _storage;
  final DateTime Function() _clock;

  final saved = Signal<List<SavedArticle>>(const []);

  Future<void> load() async {
    try {
      final text = await _storage.read(key);
      if (text == null) return;
      saved.value = [
        for (final item in jsonDecode(text) as List<Object?>)
          if (item is Map<String, Object?>) SavedArticle.fromJson(item),
      ];
    } catch (error, stackTrace) {
      developer.log(
        'Could not read the saved stories',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  bool isSaved(String url) =>
      saved.value.any((item) => item.article.url == url);

  /// The saved copy of the story at [url], if it is saved.
  Article? find(String url) {
    for (final item in saved.value) {
      if (item.article.url == url) return item.article;
    }
    return null;
  }

  /// Saves [article], or updates the saved copy. [saved] is when it was
  /// saved, now by default; the list stays newest first, so an undone
  /// removal goes back where it was.
  Future<void> save(Article article, {DateTime? saved}) async {
    final earlier = find(article.url);
    // Keep text found earlier when the new copy has none.
    final kept = article.hasContent || earlier == null
        ? article
        : article.copyWith(content: earlier.content);
    this.saved.value = [
      SavedArticle(article: kept, saved: saved ?? _clock()),
      for (final item in this.saved.value)
        if (item.article.url != article.url) item,
    ]..sort((a, b) => b.saved.compareTo(a.saved));
    await _write();
  }

  Future<void> remove(String url) async {
    saved.value = [
      for (final item in saved.value)
        if (item.article.url != url) item,
    ];
    await _write();
  }

  /// Saves [article], or forgets it when it is saved. Returns whether it is
  /// saved now.
  Future<bool> toggle(Article article) async {
    if (isSaved(article.url)) {
      await remove(article.url);
      return false;
    }
    await save(article);
    return true;
  }

  /// Keeps [content] as the text of the saved story at [url], if it is
  /// saved.
  Future<void> attachContent(String url, List<ArticleBlock> content) async {
    final article = find(url);
    if (content.isEmpty || article == null || article.hasContent) return;
    saved.value = [
      for (final item in saved.value)
        if (item.article.url == url)
          SavedArticle(
            article: item.article.copyWith(content: content),
            saved: item.saved,
          )
        else
          item,
    ];
    await _write();
  }

  Future<void> _write() async {
    try {
      await _storage.write(
        key,
        jsonEncode([for (final item in saved.value) item.toJson()]),
      );
    } catch (error) {
      developer.log('Could not keep the saved stories', error: error);
    }
  }

  void dispose() => saved.dispose();
}

/// The stories someone has opened, so lists can show them as read.
final class ReadHistory {
  ReadHistory({required this._storage, this.limit = 500});

  static const key = 'readHistory';

  final JustKeyValueStorage _storage;

  /// How many stories are remembered; the oldest are forgotten first.
  final int limit;

  final read = Signal<Set<String>>(const {});

  Future<void> load() async {
    try {
      final text = await _storage.read(key);
      if (text == null) return;
      read.value = {
        for (final url in jsonDecode(text) as List<Object?>) url as String,
      };
    } catch (error) {
      developer.log('Could not read the reading history', error: error);
    }
  }

  bool isRead(String url) => read.value.contains(url);

  Future<void> markRead(String url) async {
    if (read.value.contains(url)) return;
    final urls = [...read.value, url];
    final excess = urls.length - limit;
    read.value = Set.unmodifiable(excess > 0 ? urls.skip(excess) : urls);
    await _storage.write(key, jsonEncode(read.value.toList()));
  }

  Future<void> clear() async {
    read.value = const {};
    await _storage.delete(key);
  }

  void dispose() => read.dispose();
}
