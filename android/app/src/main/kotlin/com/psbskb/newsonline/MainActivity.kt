package com.psbskb.newsonline

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Shares stories and opens them in the browser for the Dart side
 * (lib/app/platform/link_actions_io.dart), with Android's own intents
 * instead of plugins.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "share" -> result.success(
                        share(
                            title = call.argument<String>("title").orEmpty(),
                            url = call.argument<String>("url").orEmpty(),
                        ),
                    )
                    "open" -> result.success(open(call.argument<String>("url").orEmpty()))
                    else -> result.notImplemented()
                }
            }
    }

    /** Shows the system share sheet with the story's headline and link. */
    private fun share(title: String, url: String): Boolean {
        if (url.isBlank()) return false
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, title)
            putExtra(Intent.EXTRA_TITLE, title)
            putExtra(Intent.EXTRA_TEXT, if (title.isBlank()) url else "$title\n$url")
        }
        return try {
            startActivity(Intent.createChooser(send, null))
            true
        } catch (error: ActivityNotFoundException) {
            false
        }
    }

    /** Opens [url] in the browser, or in the publisher's own app. */
    private fun open(url: String): Boolean {
        val uri = Uri.parse(url)
        if (uri.scheme != "https" && uri.scheme != "http") return false
        return try {
            startActivity(
                Intent(Intent.ACTION_VIEW, uri)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            true
        } catch (error: ActivityNotFoundException) {
            false
        }
    }

    private companion object {
        const val CHANNEL = "com.psbskb.newsonline/links"
    }
}
