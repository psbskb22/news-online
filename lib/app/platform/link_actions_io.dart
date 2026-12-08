import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:news_online/app/platform/link_actions.dart';

/// Android: the app's own Kotlin code (MainActivity.kt) shows the share
/// sheet and opens the browser. Desktops open links with the system's own
/// command and copy them to share. iOS copies links.
final class PlatformLinkActions implements LinkActions {
  static const channel = MethodChannel('com.psbskb.newsonline/links');

  @override
  Future<ShareResult> share({
    required String title,
    required String url,
  }) async {
    if (Platform.isAndroid) {
      try {
        final shared = await channel.invokeMethod<bool>('share', {
          'title': title,
          'url': url,
        });
        if (shared ?? false) return ShareResult.shared;
      } on PlatformException catch (error) {
        developer.log('Could not share', error: error);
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
    try {
      if (Platform.isAndroid) {
        return await channel.invokeMethod<bool>('open', {'url': url}) ?? false;
      }
      final ProcessResult result;
      if (Platform.isWindows) {
        result = await Process.run('rundll32', [
          'url.dll,FileProtocolHandler',
          url,
        ]);
      } else if (Platform.isMacOS) {
        result = await Process.run('open', [url]);
      } else if (Platform.isLinux) {
        result = await Process.run('xdg-open', [url]);
      } else {
        return false;
      }
      return result.exitCode == 0;
    } on Exception catch (error) {
      developer.log('Could not open $url', error: error);
      return false;
    }
  }
}
