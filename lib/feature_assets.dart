import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A fork's assets live under `packages/<name>/` once it is a dependency, but
/// its code still asks for `assets/...`. This finds them there first.
class FeatureAssetBundle extends CachingAssetBundle {
  FeatureAssetBundle(this.package);

  final String package;

  @override
  Future<ByteData> load(String key) async {
    if (!key.startsWith('packages/')) {
      try {
        return await rootBundle.load('packages/$package/$key');
      } on FlutterError {
        // Not one of the fork's own assets.
      }
    }
    return rootBundle.load(key);
  }
}

/// Covers code that reads `rootBundle` directly, which no widget can redirect.
/// The first package that has the asset wins.
class SuperAppBinding extends WidgetsFlutterBinding {
  static const packages = ['tmail_ui_user', 'twake_chat'];

  @override
  BinaryMessenger createBinaryMessenger() =>
      FeatureAssetMessenger(super.createBinaryMessenger());
}

@visibleForTesting
class FeatureAssetMessenger implements BinaryMessenger {
  FeatureAssetMessenger(this._inner);

  final BinaryMessenger _inner;

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    if (channel != 'flutter/assets' || message == null) {
      return _inner.send(channel, message);
    }
    return _loadAsset(message);
  }

  Future<ByteData?> _loadAsset(ByteData message) async {
    final found = await _inner.send('flutter/assets', message);
    if (found != null) return found;
    final key = utf8.decode(Uint8List.sublistView(message));
    if (key.startsWith('packages/')) return null;
    for (final package in SuperAppBinding.packages) {
      final path = utf8.encode('packages/$package/$key');
      final data = await _inner.send(
        'flutter/assets',
        ByteData.sublistView(path),
      );
      if (data != null) return data;
    }
    return null;
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      _inner.setMessageHandler(channel, handler);

  @override
  // ignore: deprecated_member_use
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    ui.PlatformMessageResponseCallback? callback,
  ) =>
      // ignore: deprecated_member_use
      _inner.handlePlatformMessage(channel, data, callback);
}
