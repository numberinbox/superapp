import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:numberinbox_docs/numberinbox_docs.dart';
import 'package:numberinbox_phone/numberinbox_phone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superapp/docs_host.dart';

/// The app's one lookup of names by number, for all four tabs.
final peopleNames = PeopleNames(saved: allowedContacts);

/// The names the phone has for numbers.
class PeopleNames extends ChangeNotifier {
  PeopleNames({required this.saved});

  /// The phone's contacts, their numbers as saved.
  final Future<List<Person>> Function() saved;

  Map<String, String> _names = const {};

  static const _key = 'people.countries';

  static String _digits(String number) => number.replaceAll(RegExp(r'\D'), '');

  /// The numbers said to be which, by the number as saved. No names.
  Future<Map<String, String>> _chosen() async {
    final kept = (await SharedPreferences.getInstance()).getString(_key);
    return kept == null ? {} : (jsonDecode(kept) as Map).cast<String, String>();
  }

  /// Reads the contacts again whenever the app comes back to the front.
  void follow() => _front ??= AppLifecycleListener(onResume: load);

  AppLifecycleListener? _front;

  @override
  void dispose() {
    _front?.dispose();
    super.dispose();
  }

  /// The name for [number], in international form.
  String? nameOf(String number) => _names[number];

  /// Every name, by number, read afresh.
  Future<Map<String, String>> names() async {
    await load();
    return Map.unmodifiable(_names);
  }

  int _reads = 0;

  Future<void> load() async {
    final read = ++_reads;
    final parser = PhoneNumberParser();
    final names = <String, String>{};
    final contacts = await saved();
    final chosen = await _chosen();
    for (final person in contacts) {
      final number =
          parser.parseRecipientToE164(person.number) ??
          chosen[_digits(person.number)];
      if (number != null) {
        names.putIfAbsent(number, () => person.name);
      }
    }
    if (read != _reads || mapEquals(names, _names)) return;
    _names = names;
    notifyListeners();
  }

  /// [saved] was said to be [number].
  Future<void> choose(String saved, String number) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _key,
      jsonEncode({...await _chosen(), _digits(saved): number}),
    );
    await load();
  }
}
