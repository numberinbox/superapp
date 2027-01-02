package com.linagora.android.tmail

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint

// The one copy of the Dart app, whether a screen or a notification starts it.
// Chat must never run twice: both would write the same encryption keys.
object AppEngine {
    // Kept in Flutter's cache: a screen borrows it by this name, and so never destroys it.
    const val ID = "app"

    val current: FlutterEngine?
        get() = FlutterEngineCache.getInstance().get(ID)

    fun get(context: Context): FlutterEngine =
        current ?: FlutterEngine(context.applicationContext)
            .also { FlutterEngineCache.getInstance().put(ID, it) }

    /** For a notification: the app runs with no screen until it is opened. */
    fun start(context: Context): FlutterEngine {
        val engine = get(context)
        if (!engine.dartExecutor.isExecutingDart) {
            engine.localizationPlugin.sendLocalesToFlutter(context.resources.configuration)
            engine.dartExecutor.executeDartEntrypoint(DartEntrypoint.createDefault())
        }
        return engine
    }

    // Closing the app ends it, as before: a tap on a notification then starts
    // it afresh and finds what was tapped.
    fun end() {
        val engine = current ?: return
        FlutterEngineCache.getInstance().remove(ID)
        engine.destroy()
    }
}
