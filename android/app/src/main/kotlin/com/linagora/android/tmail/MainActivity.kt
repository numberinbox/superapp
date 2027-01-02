package com.linagora.android.tmail

import android.os.Build
import android.annotation.SuppressLint
import android.os.Bundle
import android.os.PersistableBundle
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugins.GeneratedPluginRegistrant
import android.content.Intent.FLAG_ACTIVITY_NEW_TASK

class MainActivity: FlutterFragmentActivity() {

    @SuppressLint("RestrictedApi") // AndroidX restricts the inherited public Activity callback.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean =
        EditorKeyDispatch.dispatch(currentFocus, event) { super.dispatchKeyEvent(it) }

    override fun onCreate(savedInstanceState: Bundle?) {
        removeSplashWithoutFade()
        // Before super, which may restore a screen that asks for the engine.
        AppEngine.get(this)
        newest = this
        super.onCreate(savedInstanceState)
        // Only the ringing call shows over the lock screen, never mail or chats.
        CallScreen.showWhenLocked(this, false)
    }

    override fun onCreate(savedInstanceState: Bundle?, persistentState: PersistableBundle?) {
        removeSplashWithoutFade()
        if (intent.getIntExtra("org.chromium.chrome.extra.TASK_ID", -1) == this.taskId) {
            this.finish()
            intent.addFlags(FLAG_ACTIVITY_NEW_TASK);
            startActivity(intent);
        }
        super.onCreate(savedInstanceState, persistentState)
    }

    private fun removeSplashWithoutFade() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splashScreenView ->
                splashScreenView.remove()
            }
        }
    }

    override fun getCachedEngineId(): String = AppEngine.ID

    // The engine is the app's: Flutter must not destroy it with a screen.
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onDestroy() {
        super.onDestroy()
        if (newest !== this) return
        newest = null
        if (isFinishing) AppEngine.end()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        GeneratedPluginRegistrant.registerWith(flutterEngine)

        NotificationGroup().register(flutterEngine, applicationContext)
        AndroidSelectionHandles(this).register(flutterEngine)
        CallScreen.register(flutterEngine, this)
        // Flutter does not start a borrowed engine's Dart code.
        AppEngine.start(this)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        CallScreen.unregister(flutterEngine)
    }

    private companion object {
        // The screen opened last: one still closing must not end the engine under it.
        var newest: MainActivity? = null
    }
}
