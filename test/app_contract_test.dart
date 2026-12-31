// The app's calls against the API's own contract. app-api.json is a copy of
// apps/api/src/test/resources/app-contract/app-api.json in numberinbox/platform,
// whose tests replay it against the server: copy it again when it changes.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/features/recovery_key_store.dart';
import 'package:tmail_ui_user/features/numberinbox/auth/numberinbox_auth_client.dart';
import 'package:tmail_ui_user/features/numberinbox/chat_pass_client.dart';

final contract = jsonDecode(
  File('test/app-api.json').readAsStringSync(),
) as Map<String, dynamic>;

/// What the server answers, with a value for each field the app reads.
Map<String, dynamic> answer(Map<String, dynamic> fields) {
  final body = <String, dynamic>{};
  for (final name in fields.keys) {
    final path = name.split('.');
    var within = body;
    for (final part in path.take(path.length - 1)) {
      within = within.putIfAbsent(
        part,
        () => <String, dynamic>{},
      ) as Map<String, dynamic>;
    }
    within[path.last] = 'https://$name';
  }
  return body;
}

class _Server implements HttpClientAdapter {
  _Server(this.status, this.body);

  final int status;
  final Map<String, dynamic> body;
  final requests = <RequestOptions>[];

  Dio get dio =>
      Dio(BaseOptions(baseUrl: 'http://localhost:18080'))
        ..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const login = 'Basic bG9naW46c2VjcmV0';
const number = '+12125550132';

void main() {
  final calls = <String, Future<void> Function(Dio)>{
    'otpStart': (dio) => NumberInboxAuthClient(dio).startOtp(number),
    'otpVerify': (dio) =>
        NumberInboxAuthClient(dio)
            .verifyOtp(number, '123456', deviceId: 'device'),
    'chatPass': (dio) => ChatPassClient(dio).request(login),
    'chatRecoveryKeyPut': (dio) =>
        RecoveryKeyStore(dio, ValueNotifier(login)).saveRecoveryWords('key'),
    'chatRecoveryKeyGet': (dio) =>
        RecoveryKeyStore(dio, ValueNotifier(login)).getRecoveryWords(),
  };

  for (final MapEntry(key: name, value: send) in calls.entries) {
    test('$name is sent and read as the API expects', () async {
      final call = contract['calls'][name] as Map<String, dynamic>;
      final server = _Server(
        call['status'] as int,
        answer(call['response'] as Map<String, dynamic>),
      );

      await send(server.dio);

      final sent = server.requests.single;
      expect(sent.method, call['method']);
      expect(sent.path, call['path']);
      expect(
        sent.headers['Authorization'],
        call['auth'] == 'basic' ? login : isNull,
      );
      expect(
        (sent.data as Map?)?.keys.toSet(),
        (call['request'] as Map?)?.keys.toSet(),
      );
    });
  }

  test('each error code of the API is told apart', () async {
    final errors = {...contract['errors'] as Map<String, dynamic>}
      ..remove('_about');
    final mapped = {
      'invalid_e164': isA<InvalidE164Exception>(),
      'otp_invalid': isA<OtpInvalidException>(),
      'rate_limited': isA<RateLimitedException>(),
    };
    expect(errors.keys.toSet(), mapped.keys.toSet());

    for (final MapEntry(key: code, value: status) in errors.entries) {
      final server = _Server(status as int, {'error': code});
      await expectLater(
        NumberInboxAuthClient(server.dio).startOtp(number),
        throwsA(mapped[code]),
      );
    }
  });
}
