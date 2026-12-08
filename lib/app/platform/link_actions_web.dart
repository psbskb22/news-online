import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/services.dart';
import 'package:news_online/app/platform/link_actions.dart';
import 'package:web/web.dart' as web;

/// The browser's Web Share API where it has one, else the clipboard; links
/// open in a new tab.
final class PlatformLinkActions implements LinkActions {
  @override
  Future<ShareResult> share({
    required String title,
    required String url,
  }) async {
    final navigator = web.window.navigator;
    if (navigator.has('share')) {
      final data = web.ShareData(title: title, url: url);
      try {
        await navigator.share(data).toDart;
        return ShareResult.shared;
      } catch (error) {
        // AbortError: they closed the share sheet. Anything else: copy.
        if ('$error'.contains('AbortError')) return ShareResult.dismissed;
      }
    }
    try {
      await Clipboard.setData(ClipboardData(text: url));
      return ShareResult.copied;
    } on PlatformException {
      return ShareResult.failed;
    }
  }

  @override
  Future<bool> open(String url) async {
    web.window.open(url, '_blank', 'noopener,noreferrer');
    return true;
  }
}
