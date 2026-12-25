import 'dart:convert';
import 'dart:io';

/// Account-scoped snapshots. Only the two durable demo accounts go to disk.
class LocalHistory<T> {
  LocalHistory(this.key, this.directory, this.decode, this.encode);
  final String key;
  final Directory? directory;
  final T Function(Map<String, dynamic>) decode;
  final Map<String, dynamic> Function(T) encode;
  final Map<String, List<T>> _session = {};

  File? _file(String userId) {
    if (directory == null || userId.startsWith('USR-SESSION-')) return null;
    final id = base64Url.encode(utf8.encode(userId));
    return File('${directory!.path}/$key-$id.json');
  }

  Future<List<T>> read(String userId) async {
    final file = _file(userId);
    if (file == null) return _session[userId] ?? <T>[];
    if (!await file.exists()) return <T>[];
    final records = jsonDecode(await file.readAsString()) as List;
    return records
        .map((value) => decode(value as Map<String, dynamic>))
        .toList();
  }

  Future<void> prepend(String userId, T item) async {
    final updated = [item, ...await read(userId)];
    final file = _file(userId);
    if (file == null) {
      _session[userId] = updated;
      return;
    }
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode(updated.map(encode).toList()),
      flush: true,
    );
    await temp.rename(file.path);
  }
}
