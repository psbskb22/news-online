import 'package:news_online/app/platform/link_actions_stub.dart'
    if (dart.library.io) 'package:news_online/app/platform/link_actions_io.dart'
    if (dart.library.js_interop) 'package:news_online/app/platform/link_actions_web.dart';

/// What happened when someone shared a story.
enum ShareResult {
  /// The system share sheet took it.
  shared,

  /// There's no share sheet here, so the link was copied instead.
  copied,

  /// They closed the share sheet.
  dismissed,

  /// Neither sharing nor copying worked.
  failed,
}

/// Sharing a story and opening it in the browser, with each platform's own
/// means: the app's Kotlin code on Android, the browser's APIs on the web.
abstract interface class LinkActions {
  /// The actions of the platform the app runs on.
  factory LinkActions.platform() = PlatformLinkActions;

  Future<ShareResult> share({required String title, required String url});

  /// Opens [url] in the browser. Returns whether it opened.
  Future<bool> open(String url);
}
