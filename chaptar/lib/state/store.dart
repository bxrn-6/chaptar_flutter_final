import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../db/local_db.dart';

/// Key-value settings stored in SQLite (reads come from a memory cache).
class Store {
  static final Map<String, String> _m = {};

  static Future<void> init() async {
    await LocalDb.init();
    for (final r in await LocalDb.db.query('kv')) {
      _m[r['k'] as String] = r['v'] as String;
    }
  }

  static dynamic read(String key) {
    final s = _m[key];
    return s == null ? null : jsonDecode(s);
  }

  static void write(String key, Object value) {
    final s = jsonEncode(value);
    _m[key] = s;
    LocalDb.db.insert('kv', {'k': key, 'v': s}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static void remove(String key) {
    _m.remove(key);
    LocalDb.db.delete('kv', where: 'k = ?', whereArgs: [key]);
  }
}
