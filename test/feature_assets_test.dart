import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superapp/feature_assets.dart';

class _RecordingMessenger extends Fake implements BinaryMessenger {
  final sent = <String>[];

  @override
  Future<ByteData?>? send(String channel, ByteData? message) async {
    sent.add(channel);
    return message;
  }
}

ByteData _bytes(String text) => ByteData.sublistView(utf8.encode(text));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Map<String, String> files;
  late List<String> asked;

  Future<ByteData?> serve(ByteData? message) async {
    final key = utf8.decode(Uint8List.sublistView(message!));
    asked.add(key);
    final file = files[key];
    return file == null ? null : _bytes(file);
  }

  setUp(() {
    files = {};
    asked = [];
    messenger.setMockMessageHandler('flutter/assets', serve);
  });
  tearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

  String text(ByteData data) => utf8.decode(Uint8List.sublistView(data));

  group('FeatureAssetBundle', () {
    test("a fork's own asset wins over the shared one", () async {
      files = {'packages/twake_chat/assets/a': 'chat', 'assets/a': 'shared'};
      expect(
        text(await FeatureAssetBundle('twake_chat').load('assets/a')),
        'chat',
      );
    });

    test('falls back to the shared asset', () async {
      files = {'assets/a': 'shared'};
      expect(
        text(await FeatureAssetBundle('twake_chat').load('assets/a')),
        'shared',
      );
    });

    test("never gives one fork the other's asset", () async {
      files = {'packages/tmail_ui_user/assets/a': 'mail'};
      await expectLater(
        FeatureAssetBundle('twake_chat').load('assets/a'),
        throwsFlutterError,
      );
    });

    test('a key that names its package is used as it is', () async {
      files = {'packages/icons/a': 'icon'};
      expect(
        text(await FeatureAssetBundle('twake_chat').load('packages/icons/a')),
        'icon',
      );
      expect(asked, ['packages/icons/a']);
    });

    test('a missing asset is the normal error', () async {
      await expectLater(
        FeatureAssetBundle('twake_chat').load('assets/none'),
        throwsFlutterError,
      );
    });
  });

  group('assets read without a widget', () {
    late BinaryMessenger assets;
    setUp(() => assets = FeatureAssetMessenger(messenger));

    Future<String?> load(String key) async {
      final data = await assets.send('flutter/assets', _bytes(key));
      return data == null ? null : text(data);
    }

    test('the shared asset is used first', () async {
      files = {'assets/a': 'shared', 'packages/twake_chat/assets/a': 'chat'};
      expect(await load('assets/a'), 'shared');
      expect(asked, ['assets/a']);
    });

    test('mail wins when both forks have it', () async {
      files = {
        'packages/tmail_ui_user/assets/a': 'mail',
        'packages/twake_chat/assets/a': 'chat',
      };
      expect(await load('assets/a'), 'mail');
    });

    test('chat is found when mail does not have it', () async {
      files = {'packages/twake_chat/assets/a': 'chat'};
      expect(await load('assets/a'), 'chat');
    });

    test('nothing is found for a missing asset', () async {
      expect(await load('assets/none'), isNull);
      expect(await load('packages/icons/none'), isNull);
      expect(asked.last, 'packages/icons/none');
    });

    test('other channels pass through untouched', () async {
      final inner = _RecordingMessenger();
      final reply = await FeatureAssetMessenger(inner)
          .send('flutter/platform', _bytes('hello'));
      expect(text(reply!), 'hello');
      expect(inner.sent, ['flutter/platform']);
    });
  });
}
