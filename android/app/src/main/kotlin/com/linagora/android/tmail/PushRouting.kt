package com.linagora.android.tmail

import android.content.Context
import android.content.Intent
import com.famedly.fcm_shared_isolate.FcmSharedIsolatePlugin
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

// Mail and chat share one app, so one place receives the notifications of both.
object PushRouting {
    // The mail platform names the kind of event, the chat gateway never does.
    fun isChat(dataKeys: Set<String>) = "eventType" !in dataKeys
}

/** Mail's receiver, which starts a second copy of the app: not for chat. */
class PushReceiver : FlutterFirebaseMessagingReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val extras = intent.extras
        if (extras != null && PushRouting.isChat(extras.keySet())) return
        super.onReceive(context, intent)
    }
}

/** Gives chat's notifications to chat, in the one copy of the app it runs in. */
class PushService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (!PushRouting.isChat(message.data.keys)) return super.onMessageReceived(message)
        mainExecutor { chat(AppEngine.start(applicationContext)).message(message.data) }
    }

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        // A new token alone is no reason to start the app: it asks at start.
        mainExecutor { AppEngine.current?.let { chat(it).token(token) } }
    }

    private fun mainExecutor(work: () -> Unit) {
        android.os.Handler(mainLooper).post(work)
    }

    private fun chat(engine: io.flutter.embedding.engine.FlutterEngine): FcmSharedIsolatePlugin =
        engine.plugins.get(FcmSharedIsolatePlugin::class.java) as? FcmSharedIsolatePlugin
            ?: FcmSharedIsolatePlugin().also { engine.plugins.add(it) }
}
