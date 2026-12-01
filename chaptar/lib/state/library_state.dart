import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../cloud.dart';
import '../db/local_db.dart';
import '../models.dart';
import 'store.dart';

/// SQLite is the source of truth. Changes are marked dirty and pushed to
/// Cloud Firestore in the background; remote changes are pulled (newest edit wins).
class LibraryState extends ChangeNotifier {
  String? userId;
  List<Book> _all = [];
  Set<String> offline = {};
  Set<String> marks = {};
  Map<String, List<int>> progress = {}; // bookId -> [chapter, page]
  bool online = true;

  final _sync = StreamController<String>.broadcast();
  Stream<String> get syncStream => _sync.stream;
  String lastSync = 'Saved on device';
  Timer? _debounce;
  Timer? _periodic;
  bool _syncing = false;
  bool _again = false;

  List<Book> get books => _all.where((b) => b.published).toList();
  List<Book> get drafts => _all.where((b) => b.ownerId == userId).toList();

  void setUser(String? id) {
    if (id == userId) return;
    userId = id;
    _periodic?.cancel();
    if (id == null) {
      _all = [];
      offline = {};
      marks = {};
      progress = {};
      Future.microtask(notifyListeners);
    } else {
      _loadFromDb().then((_) {
        notifyListeners();
        syncNow();
      });
      _periodic = Timer.periodic(const Duration(minutes: 3), (_) => syncNow());
    }
  }

  Future<void> _loadFromDb() async {
    final uid = userId;
    if (uid == null) return;
    await LocalDb.seedIfEmpty();
    final db = LocalDb.db;
    final rows = await db.query('books', where: 'deleted = 0', orderBy: 'updated_at DESC');
    final off = (await db.query('offline', where: 'user_id = ?', whereArgs: [uid])).map((r) => r['book_id'] as String).toSet();
    final prog = <String, List<int>>{};
    final mk = <String>{};
    for (final r in await db.query('progress', where: 'user_id = ?', whereArgs: [uid])) {
      prog[r['book_id'] as String] = [r['chapter'] as int, r['page'] as int];
      mk.addAll(List<String>.from(jsonDecode(r['marks'] as String) as List));
    }
    if (userId != uid) return; // user changed while loading
    _all = rows.map(Book.fromRow).toList();
    offline = off;
    progress = prog;
    marks = mk;
  }

  void _emit(String s) {
    lastSync = s;
    _sync.add(s);
  }

  void _scheduleSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), syncNow);
  }

  /// Push dirty rows, then pull newer rows. Last write wins by updatedAt.
  Future<void> syncNow() async {
    final uid = userId;
    if (uid == null) return;
    if (_syncing) {
      _again = true;
      return;
    }
    if (!online) {
      _emit('Offline – changes saved on device');
      return;
    }
    if (!Cloud.enabled) {
      _emit('Saved on device (cloud not set up)');
      return;
    }
    _syncing = true;
    _emit('Syncing…');
    try {
      if (FirebaseAuth.instance.currentUser == null) throw Exception('No cloud session. Log in again while online.');
      final fs = FirebaseFirestore.instance;
      final db = LocalDb.db;

      // ---- push ----
      final dirtyBooks = await db.query('books', where: 'dirty = 1 AND owner_id = ?', whereArgs: [uid]);
      if (dirtyBooks.isNotEmpty) {
        final batch = fs.batch();
        for (final r in dirtyBooks) {
          batch.set(fs.collection('books').doc(r['id'] as String), bookRowToCloud(r));
        }
        await batch.commit();
        for (final r in dirtyBooks) {
          await db.update('books', {'dirty': 0}, where: 'id = ? AND updated_at = ?', whereArgs: [r['id'], r['updated_at']]);
        }
      }
      final progCol = fs.collection('users').doc(uid).collection('progress');
      final dirtyProg = await db.query('progress', where: 'dirty = 1 AND user_id = ?', whereArgs: [uid]);
      if (dirtyProg.isNotEmpty) {
        final batch = fs.batch();
        for (final r in dirtyProg) {
          batch.set(progCol.doc(r['book_id'] as String), progressRowToCloud(r));
        }
        await batch.commit();
        for (final r in dirtyProg) {
          await db.update('progress', {'dirty': 0},
              where: 'user_id = ? AND book_id = ? AND updated_at = ?', whereArgs: [uid, r['book_id'], r['updated_at']]);
        }
      }

      // ---- pull ----
      var changed = false;
      final sinceB = (Store.read('pullBooks_$uid') ?? 0) as int;
      var maxB = sinceB;
      final snaps = await Future.wait([
        fs.collection('books').where('published', isEqualTo: true).where('updatedAt', isGreaterThan: sinceB).get(),
        fs.collection('books').where('ownerId', isEqualTo: uid).where('updatedAt', isGreaterThan: sinceB).get(),
      ]);
      final seen = <String>{};
      for (final s in snaps) {
        for (final d in s.docs) {
          if (!seen.add(d.id)) continue;
          final r = d.data();
          final ru = (r['updatedAt'] as num).toInt();
          if (ru > maxB) maxB = ru;
          final local = await db.query('books', where: 'id = ?', whereArgs: [d.id]);
          if (local.isEmpty || (local.first['updated_at'] as int) < ru) {
            await db.insert(
              'books',
              {
                'id': d.id,
                'owner_id': r['ownerId'],
                'title': r['title'],
                'author': r['author'],
                'genre': r['genre'],
                'color': r['color'],
                'published': r['published'] == true ? 1 : 0,
                'chapters': jsonEncode(r['chapters']),
                'updated_at': ru,
                'dirty': 0,
                'deleted': r['deleted'] == true ? 1 : 0,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            changed = true;
          }
        }
      }
      Store.write('pullBooks_$uid', maxB);

      final sinceP = (Store.read('pullProg_$uid') ?? 0) as int;
      var maxP = sinceP;
      final remoteProg = await progCol.where('updatedAt', isGreaterThan: sinceP).get();
      for (final d in remoteProg.docs) {
        final r = d.data();
        final ru = (r['updatedAt'] as num).toInt();
        if (ru > maxP) maxP = ru;
        final local = await db.query('progress', where: 'user_id = ? AND book_id = ?', whereArgs: [uid, d.id]);
        if (local.isEmpty || (local.first['updated_at'] as int) < ru) {
          await db.insert(
            'progress',
            {
              'user_id': uid,
              'book_id': d.id,
              'chapter': r['chapter'],
              'page': r['page'],
              'marks': jsonEncode(r['marks']),
              'updated_at': ru,
              'dirty': 0,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          changed = true;
        }
      }
      Store.write('pullProg_$uid', maxP);

      if (changed) {
        await _loadFromDb();
        notifyListeners();
      }
      _emit('Synced to cloud');
    } catch (e) {
      debugPrint('Sync error: $e');
      _emit('Sync failed – will retry');
    } finally {
      _syncing = false;
      if (_again) {
        _again = false;
        syncNow();
      }
    }
  }

  void toggleOnline() {
    online = !online;
    if (online) {
      syncNow();
    } else {
      _emit('Offline – changes saved on device');
    }
    notifyListeners();
  }

  /// Returns an error message, or null on success.
  String? toggleDownload(String id) {
    final uid = userId;
    if (uid == null) return 'Please log in.';
    if (offline.contains(id)) {
      offline.remove(id);
      LocalDb.db.delete('offline', where: 'user_id = ? AND book_id = ?', whereArgs: [uid, id]);
    } else {
      if (!online) return 'Go online to download this book.';
      offline.add(id);
      LocalDb.db.insert('offline', {'user_id': uid, 'book_id': id}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    notifyListeners();
    return null;
  }

  bool canOpen(String id) => online || offline.contains(id);

  Future<void> _writeProgress(String bookId) async {
    final uid = userId;
    if (uid == null) return;
    final p = progress[bookId] ?? [0, 0];
    final m = marks.where((k) => k.startsWith('$bookId:')).toList();
    await LocalDb.db.insert(
      'progress',
      {
        'user_id': uid,
        'book_id': bookId,
        'chapter': p[0],
        'page': p[1],
        'marks': jsonEncode(m),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
        'dirty': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _scheduleSync();
  }

  void saveProgress(String id, int chapter, int page) {
    progress[id] = [chapter, page];
    _writeProgress(id);
  }

  bool toggleMark(String key) {
    final added = marks.add(key);
    if (!added) marks.remove(key);
    _writeProgress(key.split(':').first);
    notifyListeners();
    return added;
  }

  Book newDraft(String author) {
    final d = Book(
      id: 'd${DateTime.now().millisecondsSinceEpoch}',
      ownerId: userId ?? '',
      title: '',
      author: author,
      genre: genres.first,
      chapters: [Chapter('Chapter 1', '')],
    );
    _all.insert(0, d);
    saveBook(d);
    return d;
  }

  /// Called on every keystroke: instant SQLite save, debounced cloud sync.
  void saveBook(Book d) {
    d.updatedAt = DateTime.now().millisecondsSinceEpoch;
    final i = _all.indexWhere((b) => b.id == d.id);
    if (i >= 0) {
      _all[i] = d;
    } else {
      _all.insert(0, d);
    }
    LocalDb.db.insert('books', d.toRow(dirty: 1), conflictAlgorithm: ConflictAlgorithm.replace);
    if (online) {
      _scheduleSync();
    } else {
      _emit('Offline – draft will sync when online');
    }
    notifyListeners();
  }

  void deleteDraft(Book d) {
    _all.removeWhere((b) => b.id == d.id);
    LocalDb.db.update(
      'books',
      {'deleted': 1, 'dirty': 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [d.id],
    );
    _scheduleSync();
    notifyListeners();
  }

  String? publish(Book d) {
    if (d.title.trim().isEmpty) return 'Add a book title before publishing.';
    if (!d.chapters.any((c) => c.text.trim().isNotEmpty)) return 'Write at least one chapter before publishing.';
    if (!online) return 'Go online to publish. Your draft is safe on this device.';
    d.published = true;
    saveBook(d);
    return null;
  }

  String? unpublish(Book d) {
    d.published = false;
    saveBook(d);
    return null;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _periodic?.cancel();
    _sync.close();
    super.dispose();
  }
}
