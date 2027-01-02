package com.linagora.android.tmail;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.os.SystemClock;
import androidx.test.platform.app.InstrumentationRegistry;
import io.flutter.embedding.android.FlutterFragment;
import io.flutter.embedding.engine.FlutterEngine;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.After;
import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.Timeout;

import static org.junit.Assert.*;

/**
 * The one engine of the app outlives its screens, and ends once: when the user closes the app.
 *
 * <p>Waits for the screen itself, never for the app to be idle: a Dart app that animates never is.
 */
public class AppEngineTest {
    private static final long TIMEOUT_MILLIS = 15000;

    private final Instrumentation instrumentation = InstrumentationRegistry.getInstrumentation();
    private final List<MainActivity> opened = new ArrayList<>();

    @Rule
    public final Timeout timeout = Timeout.seconds(90);

    @After
    public void tearDown() {
        for (MainActivity activity : opened) close(activity);
    }

    @Test
    public void aRebuiltScreenKeepsTheEngine() {
        MainActivity first = open();
        FlutterEngine engine = current();
        AtomicBoolean destroyed = watch(engine);

        MainActivity rebuilt = next(() -> first.recreate());

        assertFalse(destroyed.get());
        assertSame(engine, current());
        onMain(() -> {
            assertSame(engine, shownBy(rebuilt));
            // What a notification asks for.
            assertSame(engine, AppEngine.INSTANCE.start(instrumentation.getTargetContext()));
        });
    }

    @Test
    public void closingTheAppEndsTheEngineAndOpeningItStartsAnother() {
        MainActivity first = open();
        FlutterEngine engine = current();
        AtomicBoolean destroyed = watch(engine);

        close(first);

        assertTrue(destroyed.get());
        assertNull(current());

        MainActivity again = open();
        FlutterEngine second = current();
        assertNotNull(second);
        assertNotSame(engine, second);
        onMain(() -> assertSame(second, shownBy(again)));
    }

    @Test
    public void aScreenOpenedWhileTheOldOneClosesKeepsTheEngine() {
        MainActivity old = open();
        FlutterEngine engine = current();
        AtomicBoolean destroyed = watch(engine);

        MainActivity newer = next(() -> {
            old.finish();
            old.startActivity(intent(old));
        });
        await(old::isDestroyed);

        assertFalse(destroyed.get());
        assertSame(engine, current());
        onMain(() -> assertSame(engine, shownBy(newer)));
    }

    private static Intent intent(Context context) {
        return new Intent(context, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
    }

    private MainActivity open() {
        Context context = instrumentation.getTargetContext();
        return next(() -> context.startActivity(intent(context)));
    }

    /** Runs what opens a screen, and returns it once it is created. */
    private MainActivity next(Runnable work) {
        Instrumentation.ActivityMonitor monitor =
            instrumentation.addMonitor(MainActivity.class.getName(), null, false);
        onMain(work);
        Activity activity = instrumentation.waitForMonitorWithTimeout(monitor, TIMEOUT_MILLIS);
        instrumentation.removeMonitor(monitor);
        assertNotNull("no screen opened", activity);
        // The monitor answers before onCreate has finished.
        onMain(() -> {});
        opened.add((MainActivity) activity);
        return (MainActivity) activity;
    }

    private void close(MainActivity activity) {
        onMain(activity::finish);
        await(activity::isDestroyed);
    }

    private void await(java.util.function.BooleanSupplier done) {
        long deadline = SystemClock.uptimeMillis() + TIMEOUT_MILLIS;
        while (!done.getAsBoolean() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50);
        assertTrue("timed out", done.getAsBoolean());
        onMain(() -> {});
    }

    private static FlutterEngine shownBy(MainActivity activity) {
        return ((FlutterFragment) activity.getSupportFragmentManager().getFragments().get(0))
            .getFlutterEngine();
    }

    private FlutterEngine current() {
        AtomicReference<FlutterEngine> engine = new AtomicReference<>();
        onMain(() -> engine.set(AppEngine.INSTANCE.getCurrent()));
        return engine.get();
    }

    private AtomicBoolean watch(FlutterEngine engine) {
        AtomicBoolean destroyed = new AtomicBoolean();
        onMain(() -> engine.addEngineLifecycleListener(new FlutterEngine.EngineLifecycleListener() {
            @Override
            public void onPreEngineRestart() {}

            @Override
            public void onEngineWillDestroy() {
                destroyed.set(true);
            }
        }));
        return destroyed;
    }

    private void onMain(Runnable work) {
        instrumentation.runOnMainSync(work);
    }
}
