import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../data/seed.dart';
import 'db_factory.dart';

/// Local SQLite database: users, books, offline downloads, progress, settings.
class LocalDb {
  static late Database db;

  static Future<void> init() async {
    await initDbFactory();
    final path = kIsWeb ? 'chaptar.db' : p.join(await getDatabasesPath(), 'chaptar.db');
    db = await openDatabase(path, version: 1, onCreate: (d, _) async {
      await d.execute('CREATE TABLE users(id TEXT PRIMARY KEY, name TEXT, email TEXT UNIQUE, role TEXT, pass_hash TEXT)');
      await d.execute(
          'CREATE TABLE books(id TEXT PRIMARY KEY, owner_id TEXT, title TEXT, author TEXT, genre TEXT, color INTEGER, published INTEGER, chapters TEXT, updated_at INTEGER, dirty INTEGER DEFAULT 0, deleted INTEGER DEFAULT 0)');
      await d.execute('CREATE TABLE offline(user_id TEXT, book_id TEXT, PRIMARY KEY(user_id, book_id))');
      await d.execute(
          'CREATE TABLE progress(user_id TEXT, book_id TEXT, chapter INTEGER, page INTEGER, marks TEXT, updated_at INTEGER, dirty INTEGER DEFAULT 0, PRIMARY KEY(user_id, book_id))');
      await d.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
    });
  }

  static Future<void> seedIfEmpty() async {
    final n = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM books'));
    if (n != null && n > 0) return;
    for (final b in seedBooks()) {
      b.ownerId = 'seed';
      b.updatedAt = 1;
      await db.insert('books', b.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  static Future<Map<String, Object?>?> userByEmail(String email) async {
    final r = await db.query('users', where: 'email = ?', whereArgs: [email]);
    return r.isEmpty ? null : r.first;
  }

  static Future<Map<String, Object?>?> userById(String id) async {
    final r = await db.query('users', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }

  static Future<void> saveUser(String id, String name, String email, String role, String hash) =>
      db.insert('users', {'id': id, 'name': name, 'email': email, 'role': role, 'pass_hash': hash},
          conflictAlgorithm: ConflictAlgorithm.replace);
}
