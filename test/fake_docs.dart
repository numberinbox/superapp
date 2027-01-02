import 'package:numberinbox_docs/numberinbox_docs.dart';

/// Documents in memory, for whichever login opens them.
class FakeDocs implements DocsStore {
  final folders = <String, List<DocFile>>{};
  final logins = <String>[];
  String _login = '';

  DocsStore call(String login) {
    _login = login;
    return this;
  }

  @override
  Future<List<DocFile>> list([DocFile? folder]) async {
    logins.add(_login);
    return folders[folder?.name ?? ''] ?? [];
  }

  @override
  Future<OpenedDocument> open(DocFile file) => throw UnimplementedError();

  /// The tab is what is tested here, not what Docs does with files.
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
