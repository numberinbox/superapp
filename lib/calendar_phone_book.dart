import 'package:flutter/widgets.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart';
import 'package:numberinbox_docs/numberinbox_docs.dart';
import 'package:superapp/docs_host.dart';

/// The phone's contacts and numbers, for Calendar, read as they are for Docs.
class CalendarPhoneBook implements PhoneBook {
  const CalendarPhoneBook([this.phone = const PhoneDocsHost()]);

  final DocsHost phone;

  @override
  Future<List<Contact>> contacts() async => [
    for (final person in await phone.contacts())
      Contact(name: person.name, number: person.number),
  ];

  @override
  Future<Map<String, String>> names() => phone.names();

  @override
  String? international(String typed) => phone.international(typed);

  @override
  Future<String?> withCountry(
    BuildContext context,
    String local, {
    String? name,
  }) => phone.withCountry(context, local, name: name);
}
