import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/features/recovery_key_store.dart';

class _Server implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 204;
  String body = '';
  bool down = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (down) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'refused',
      );
    }
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const login = 'Basic bG9naW46c2VjcmV0';
  late _Server server;
  late ValueNotifier<String?> mailLogin;
  late RecoveryKeyStore store;

  setUp(() {
    server = _Server();
    mailLogin = ValueNotifier(login);
    store = RecoveryKeyStore(
      Dio(BaseOptions(baseUrl: 'http://localhost:18080'))
        ..httpClientAdapter = server,
      mailLogin,
    );
  });

  test('saves with the mail login', () async {
    expect(await store.saveRecoveryWords('the key'), isTrue);

    final sent = server.requests.single;
    expect(sent.method, 'PUT');
    expect(sent.path, '/v1/chat/recovery-key');
    expect(sent.headers['Authorization'], login);
    expect(sent.data, {'recoveryKey': 'the key'});
  });

  test('reads the saved key', () async {
    server
      ..status = 200
      ..body = jsonEncode({'recoveryKey': 'the key'});

    expect((await store.getRecoveryWords()).words, 'the key');

    final sent = server.requests.single;
    expect(sent.method, 'GET');
    expect(sent.path, '/v1/chat/recovery-key');
    expect(sent.headers['Authorization'], login);
  });

  test('a missing key is an error chat already handles', () async {
    server.status = 404;

    await expectLater(store.getRecoveryWords(), throwsA(isA<DioException>()));
  });

  test('a key that could not be saved is never reported as saved', () async {
    server.down = true;
    await expectLater(
      store.saveRecoveryWords('the key'),
      throwsA(isA<DioException>()),
    );

    server
      ..down = false
      ..status = 500;
    await expectLater(
      store.saveRecoveryWords('the key'),
      throwsA(isA<DioException>()),
    );
  });

  test('signed out, nothing is sent', () async {
    mailLogin.value = null;

    await expectLater(store.getRecoveryWords(), throwsStateError);
    await expectLater(store.saveRecoveryWords('the key'), throwsStateError);
    expect(server.requests, isEmpty);
  });

  test('delete sends nothing and reports done', () async {
    expect(await store.deleteRecoveryWords(), isTrue);
    expect(server.requests, isEmpty);
  });
}
