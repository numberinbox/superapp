import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:twake_chat/data/datasource/recovery_words_data_source.dart';
import 'package:twake_chat/domain/model/recovery_words/recovery_words.dart';

/// Keeps chat's recovery key in the NumberInbox API, under the number signed in
/// to mail.
class RecoveryKeyStore implements RecoveryWordsDataSource {
  const RecoveryKeyStore(this._dio, this._mailLogin);

  static const _path = '/v1/chat/recovery-key';

  final Dio _dio;
  final ValueListenable<String?> _mailLogin;

  /// Throws when none is saved, which chat reads as "no key".
  @override
  Future<RecoveryWords> getRecoveryWords() async {
    final response = await _dio.get<Map<String, dynamic>>(
      _path,
      options: _signedIn(),
    );
    return RecoveryWords(response.data!['recoveryKey'] as String);
  }

  @override
  Future<bool> saveRecoveryWords(String recoveryWords) async {
    await _dio.put<void>(
      _path,
      data: {'recoveryKey': recoveryWords},
      options: _signedIn(),
    );
    return true;
  }

  /// Nothing to do: saving replaces the key, and deleting the account removes
  /// it.
  @override
  Future<bool> deleteRecoveryWords() async => true;

  Options _signedIn() {
    final login = _mailLogin.value;
    if (login == null) throw StateError('signed out');
    return Options(headers: {'Authorization': login});
  }
}
