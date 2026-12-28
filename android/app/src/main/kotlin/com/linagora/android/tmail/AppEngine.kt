package com.linagora.android.tmail

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint

// The one copy of the Dart app, whether a screen or a notification starts it.
// Chat must never run twice: both would write the same encryption keys.
object AppEngine {
    var current: FlutterEngine? = null
        private set

    fun get(context: Context): FlutterEngine =
        current ?: FlutterEngine(context.applicationContext).also { current = it }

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
        current?.destroy()
        current = null
    }
}
