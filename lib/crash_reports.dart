import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Only store builds carry an address, so no other build sends anything.
const _dsn = String.fromEnvironment('CRASH_REPORTS_DSN');

/// One Sentry for mail, chat and calendar. Not mail's own, which waits for a
/// server setting we don't serve. The app opens even when this fails.
Future<void> startCrashReports({
  String dsn = _dsn,
  Future<void> Function(void Function(SentryFlutterOptions) configure) init =
      SentryFlutter.init,
}) async {
  if (dsn.isEmpty) return;
  try {
    await init(
      (options) => crashReportOptions(
        options,
        dsn,
        const String.fromEnvironment(
          'CRASH_REPORTS_ENVIRONMENT',
          defaultValue: 'production',
        ),
      ),
    );
  } catch (error, stack) {
    debugPrint('Crash reports failed to start: $error\n$stack');
  }
}

/// For a failure the app catches itself. Does nothing before a start.
void reportCrash(Object error, StackTrace stack) {
  Sentry.captureException(error, stackTrace: stack);
}

/// Crashes and errors only: nothing that follows what a person does.
void crashReportOptions(
  SentryFlutterOptions options,
  String dsn,
  String environment,
) {
  const release = String.fromEnvironment('SENTRY_RELEASE');
  options
    ..dsn = dsn
    ..environment = environment
    ..release = release.isEmpty ? null : release
    ..beforeSend = scrubbed
    ..sendDefaultPii = false
    // Chat names the user by their chat ID, which holds the phone number.
    // Native reports skip beforeSend, so nothing from here may reach them.
    ..enableScopeSync = false
    ..maxBreadcrumbs = 0
    ..enableAutoSessionTracking = false
    ..enableAutoPerformanceTracing = false
    ..enableUserInteractionTracing = false
    ..enableFramesTracking = false
    ..enableAutoNativeBreadcrumbs = false
    ..enableUserInteractionBreadcrumbs = false
    ..enablePrintBreadcrumbs = false
    ..enableLogs = false
    ..enableMetrics = false
    ..attachScreenshot = false
    ..captureFailedRequests = false
    ..sendClientReports = false;
}

/// An error's own text can quote a message or an address, so a report keeps
/// only where it broke. Chat's notes are its own words, less any identifiers.
SentryEvent scrubbed(SentryEvent event, Hint hint) {
  final contexts = Contexts(
    device: event.contexts.device?..name = null,
    operatingSystem: event.contexts.operatingSystem,
    runtimes: event.contexts.runtimes,
    app: event.contexts.app?..viewNames = null,
  );
  final note = event.message?.formatted;
  return event
    ..message = note == null ? null : SentryMessage(_anonymous(note))
    ..exceptions = event.exceptions?.map(_withoutText).toList()
    ..contexts = contexts
    ..user = null
    ..request = null
    ..breadcrumbs = null
    // ignore: deprecated_member_use
    ..extra = null
    ..tags = null
    ..fingerprint = null
    ..transaction = null
    ..serverName = null
    ..culprit = null;
}

SentryException _withoutText(SentryException exception) {
  final mechanism = exception.mechanism;
  return SentryException(
    type: exception.type,
    value: null,
    module: exception.module,
    stackTrace: exception.stackTrace,
    threadId: exception.threadId,
    mechanism: mechanism == null
        ? null
        : Mechanism(
            type: mechanism.type,
            handled: mechanism.handled,
            synthetic: mechanism.synthetic,
            isExceptionGroup: mechanism.isExceptionGroup,
            exceptionId: mechanism.exceptionId,
            parentId: mechanism.parentId,
          ),
  );
}

// Addresses, links, and chat's room, user and event IDs; then phone numbers.
final _identifiers = RegExp(r'\S*@\S*|\w+://\S+|[!$#]\S+');
final _numbers = RegExp(r'\+?\(?\d[\d ().-]{5,}\d');

String _anonymous(String text) =>
    text.replaceAll(_identifiers, '…').replaceAll(_numbers, '…');
