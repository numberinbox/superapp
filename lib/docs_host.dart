import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as device;
import 'package:numberinbox_docs/numberinbox_docs.dart';
import 'package:numberinbox_phone/numberinbox_phone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phone, for Docs: its files, share sheet and contacts.
class PhoneDocsHost implements DocsHost {
  const PhoneDocsHost();

  @override
  Future<List<PickedFile>> pickFiles() async => [
    for (final file in await FilePicker.pickFiles())
      PickedFile(
        name: file.name,
        size: file.lengthSync() ?? await file.length() ?? 0,
        open: () => file.readAsByteStream(),
      ),
  ];

  @override
  Future<void> send(String name, Uint8List bytes) => SharePlus.instance.share(
    ShareParams(files: [XFile.fromData(bytes)], fileNameOverrides: [name]),
  );

  /// Read for the share screens only; nothing of them leaves the phone.
  @override
  Future<List<Person>> contacts() async {
    try {
      final status = await Permission.contacts.request();
      if (!status.isGranted && !status.isLimited) return const [];
      final saved = await device.FlutterContacts.getAll(
        properties: device.ContactProperties.all,
      );
      return [
        for (final contact in saved)
          for (final phone in contact.phones)
            Person(
              name: contact.displayName ?? phone.number,
              number: phone.number,
            ),
      ];
    } catch (error) {
      // The type only: a failure can quote the contacts.
      debugPrint('Contacts not read: ${error.runtimeType}');
      return const [];
    }
  }

  @override
  String? international(String typed) =>
      PhoneNumberParser().parseRecipientToE164(typed);

  @override
  Future<String?> withCountry(BuildContext context, String local) =>
      resolvePhoneNumber(
        context,
        local,
        errorText: "This number isn't valid for that country",
      );
}

/// The numbers a login shared with, by the mail server's name for each person.
class KeptNumbers implements SharedNumbers {
  KeptNumbers(String login) : _key = 'docs.shared.${_userOf(login)}';

  final String _key;

  /// The address in a Basic login, never its password.
  static String _userOf(String login) {
    final encoded = login.replaceFirst('Basic ', '');
    try {
      return utf8.decode(base64.decode(encoded)).split(':').first;
    } on FormatException {
      return '';
    }
  }

  @override
  Future<Map<String, String>> read() async {
    final kept = (await SharedPreferences.getInstance()).getString(_key);
    return kept == null ? {} : (jsonDecode(kept) as Map).cast<String, String>();
  }

  @override
  Future<void> save(String id, String number) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _key,
      jsonEncode({...await read(), id: number}),
    );
  }
}
