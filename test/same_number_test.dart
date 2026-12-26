import 'package:flutter_test/flutter_test.dart';
import 'package:tmail_ui_user/features/numberinbox/contacts/phone_contact_mapper.dart';
import 'package:twake_chat/embedding/phone_identity.dart';

const _me = '@+12125550133:chat.test';

/// What a saved or typed number turns into in each app: the full number, or
/// null when the app has to ask for the country (or it is no number at all).
String? _emailNumber(String raw) {
  final address = const PhoneContactMapper().mapRecipientPhoneNumber(raw);
  return address != null && address.endsWith('@numberinbox.com')
      ? address.split('@').first
      : null;
}

String? _chatNumber(String raw) =>
    phoneNumberOfMatrixId(phoneMatrixId(raw, myUserId: _me));

void main() {
  const cases = <String, String?>{
    '+12125550124': '+12125550124',
    '+1 (212) 555-0124': '+12125550124',
    '  +1.212.555.0124  ': '+12125550124',
    '+66 81 234 5678': '+66812345678',
    '001 212 555 0124': null,
    '0066812345678': null,
    '081 234 5678': null,
    '212-555-0124': null,
    '+1 212': null,
    '+1 212 555 0124;ext=1': null,
    'call me': null,
    '': null,
  };

  test('email and chat reach the same number, or both ask', () {
    for (final entry in cases.entries) {
      expect(
        _emailNumber(entry.key),
        entry.value,
        reason: 'email ${entry.key}',
      );
      expect(_chatNumber(entry.key), entry.value, reason: 'chat ${entry.key}');
    }
  });
}
