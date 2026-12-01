package io.github.n1kob1ko.kassa

import android.app.Activity
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// "Bildschirm bleibt an" für den Kanal `kassa/screen`. Methode keepOn mit
// true oder false: setzt oder löscht FLAG_KEEP_SCREEN_ON am Fenster der
// Activity, auf dem UI-Thread, und antwortet null.
class ScreenChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL)

    init {
        channel.setMethodCallHandler(this)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "keepOn" -> {
                val on = call.arguments as? Boolean
                if (on == null) {
                    result.error("bad_args", "keepOn braucht true oder false", null)
                    return
                }
                activity.runOnUiThread {
                    if (on) {
                        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val CHANNEL = "kassa/screen"
    }
}
