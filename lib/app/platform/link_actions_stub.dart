import 'package:flutter/services.dart';
import 'package:news_online/app/platform/link_actions.dart';

/// Where there's neither dart:io nor a browser: copy links, open nothing.
final class PlatformLinkActions implements LinkActions {
  @override
  Future<ShareResult> share({
    required String title,
    required String url,
  }) async {
    await Clipboard.setData(ClipboardData(text: url));
    return ShareResult.copied;
  }

  @override
  Future<bool> open(String url) async => false;
}
