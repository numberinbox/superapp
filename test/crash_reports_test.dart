import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:superapp/crash_reports.dart';

const _dsn = 'https://key@example.invalid/1';

SentryFlutterOptions _options() {
  final options = SentryFlutterOptions();
  crashReportOptions(options, _dsn, 'test');
  return options;
}

void main() {
  test('nothing is sent from a build without an address', () async {
    var starts = 0;
    await startCrashReports(dsn: '', init: (_) async => starts++);

    expect(starts, 0);
  });

  test('a build with an address starts them', () async {
    final options = SentryFlutterOptions();
    await startCrashReports(
      dsn: _dsn,
      init: (configure) async => configure(options),
    );

    expect(options.dsn, _dsn);
    expect(options.environment, 'production');
  });

  test('the app opens when they fail to start', () async {
    await expectLater(
      startCrashReports(dsn: _dsn, init: (_) async => throw StateError('no')),
      completes,
    );
  });

  test('only crashes are collected', () {
    final options = _options();

    expect(options.tracesSampleRate, isNull);
    expect(options.maxBreadcrumbs, 0);
    // Chat names the user by their chat ID: it must not reach native reports.
    expect(options.enableScopeSync, isFalse);
    for (final (name, on) in [
      ('personal data', options.sendDefaultPii),
      ('performance tracing', options.enableAutoPerformanceTracing),
      ('interaction tracing', options.enableUserInteractionTracing),
      ('frame tracking', options.enableFramesTracking),
      ('sessions', options.enableAutoSessionTracking),
      ('native trail', options.enableAutoNativeBreadcrumbs),
      ('interaction trail', options.enableUserInteractionBreadcrumbs),
      ('print trail', options.enablePrintBreadcrumbs),
      ('logs', options.enableLogs),
      ('metrics', options.enableMetrics),
      ('screenshots', options.attachScreenshot),
      ('failed requests', options.captureFailedRequests),
      ('client reports', options.sendClientReports),
    ]) {
      expect(on, isFalse, reason: name);
    }
    expect(options.replay.sessionSampleRate, isNull);
    expect(options.replay.onErrorSampleRate, isNull);
  });

  test('a report says where it broke, and nothing about the person', () {
    const private = [
      '2125550123',
      'numberinbox.com',
      'abcdEFGH123',
      'RoomAbc123',
      'secret',
      'Bob',
    ];
    final event = SentryEvent(
      message: SentryMessage(
        'Missing-last-message: +1 (212) 555-0123 '
        '+12125550123@numberinbox.com @+12125550123:numberinbox.com '
        r'!RoomAbc123:numberinbox.com $abcdEFGH123 visibleEvents=4',
        template: 'secret %s',
        params: ['secret'],
      ),
      exceptions: [
        SentryException(
          type: 'StateError',
          value: 'Bob wrote: secret plans, call +12125550123',
          stackTrace: SentryStackTrace(
            frames: [SentryStackFrame(function: 'sendMessage', lineNo: 3)],
          ),
          mechanism: Mechanism(
            type: 'FlutterError',
            handled: false,
            description: 'secret',
            data: {'hint': 'secret'},
          ),
        ),
      ],
      user: SentryUser(email: '+12125550123@numberinbox.com', name: 'Bob'),
      request: SentryRequest(url: 'https://jmap.numberinbox.com/secret'),
      breadcrumbs: [Breadcrumb(message: 'secret')],
      transaction: 'secret',
      serverName: 'Bob',
      culprit: 'secret',
      contexts: Contexts(
        device: SentryDevice(model: 'Pixel 9', name: "Bob's phone"),
        operatingSystem: SentryOperatingSystem(name: 'Android'),
      )..['flutter_error_details'] = {'information': 'secret'},
    );

    final report = jsonEncode(scrubbed(event, Hint()).toJson());

    for (final text in private) {
      expect(report, isNot(contains(text)), reason: text);
    }
    for (final kept in [
      'StateError',
      'sendMessage',
      'Missing-last-message',
      'visibleEvents=4',
      'Pixel 9',
      'Android',
      'FlutterError',
    ]) {
      expect(report, contains(kept), reason: kept);
    }
  });
}
