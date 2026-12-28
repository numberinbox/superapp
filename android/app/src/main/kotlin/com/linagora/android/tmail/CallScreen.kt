package com.linagora.android.tmail

import android.app.Activity
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// What chat asks of its activity while a call rings, as in the chat fork's.
object CallScreen {
    private fun channel(engine: FlutterEngine) =
        MethodChannel(engine.dartExecutor.binaryMessenger, "app.twake.android.chat/call_screen")

    fun register(engine: FlutterEngine, activity: Activity) =
        channel(engine).setMethodCallHandler { call, result ->
            when (call.method) {
                "showWhenLocked" -> {
                    showWhenLocked(activity, call.arguments == true)
                    result.success(null)
                }
                "unlock" -> unlock(activity) { result.success(it) }
                "canUseFullScreenIntent" -> result.success(canUseFullScreenIntent(activity))
                else -> result.notImplemented()
            }
        }

    fun unregister(engine: FlutterEngine) = channel(engine).setMethodCallHandler(null)

    fun showWhenLocked(activity: Activity, show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            activity.setShowWhenLocked(show)
            activity.setTurnScreenOn(show)
            return
        }
        @Suppress("DEPRECATION")
        val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
        if (show) activity.window.addFlags(flags) else activity.window.clearFlags(flags)
    }

    private fun unlock(activity: Activity, done: (Boolean) -> Unit) {
        val keyguard = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!keyguard.isKeyguardLocked || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            done(!keyguard.isKeyguardLocked)
            return
        }
        keyguard.requestDismissKeyguard(activity, object : KeyguardManager.KeyguardDismissCallback() {
            override fun onDismissSucceeded() = done(true)
            override fun onDismissCancelled() = done(false)
            override fun onDismissError() = done(false)
        })
    }

    private fun canUseFullScreenIntent(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return true
        val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return notifications.canUseFullScreenIntent()
    }
}
