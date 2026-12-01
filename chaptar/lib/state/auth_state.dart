import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../cloud.dart';
import '../db/local_db.dart';
import '../models.dart';
import 'store.dart';

class AuthState extends ChangeNotifier {
  String id = '';
  String name = '';
  String email = '';
  Role? role;

  bool get signedIn => role != null;
  bool get canRead => role != Role.writer;
  bool get canWrite => role != Role.reader;
  String get roleLabel => switch (role) {
        Role.reader => 'Reader',
        Role.writer => 'Writer',
        _ => 'Reader & Writer',
      };

  Role _role(String s) => Role.values.firstWhere((r) => r.name == s, orElse: () => Role.reader);
  String _hash(String email, String pass) => sha256.convert(utf8.encode('$email:$pass')).toString();

  String _msg(FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-email' => 'Incorrect email or password.',
        'email-already-in-use' => 'That email is already registered.',
        'weak-password' => 'Use a stronger password (at least 6 characters).',
        'too-many-requests' => 'Too many attempts. Try again later.',
        _ => e.message ?? 'Something went wrong.',
      };

  void _set(String i, String n, String e, Role r) {
    id = i;
    name = n;
    email = e;
    role = r;
    Store.write('session', i);
    notifyListeners();
  }

  /// Restores the previous session from SQLite (works offline).
  Future<void> restore() async {
    final sid = Store.read('session') as String?;
    if (sid == null) return;
    final u = await LocalDb.userById(sid);
    if (u != null) _set(u['id'] as String, u['name'] as String, u['email'] as String, _role(u['role'] as String));
  }

  /// Returns an error message, or null on success.
  Future<String?> register(String n, String e, String p, Role r) async {
    e = e.trim().toLowerCase();
    n = n.trim();
    String uid;
    if (Cloud.enabled) {
      try {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: e, password: p);
        final u = cred.user!;
        uid = u.uid;
        await u.updateDisplayName(n);
        await FirebaseFirestore.instance.collection('users').doc(uid).set({'name': n, 'email': e, 'role': r.name});
      } on FirebaseAuthException catch (ex) {
        if (ex.code == 'network-request-failed') return 'No internet connection. Registration needs to be online.';
        return _msg(ex);
      } catch (_) {
        return 'Could not reach the server. Check your connection and try again.';
      }
    } else {
      if (await LocalDb.userByEmail(e) != null) return 'That email is already registered.';
      uid = 'u${DateTime.now().millisecondsSinceEpoch}';
    }
    await LocalDb.saveUser(uid, n, e, r.name, _hash(e, p));
    _set(uid, n, e, r);
    return null;
  }

  /// Online: checks Firebase. Offline: checks the credentials cached in SQLite.
  Future<String?> login(String e, String p) async {
    e = e.trim().toLowerCase();
    final hash = _hash(e, p);
    if (Cloud.enabled) {
      try {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(email: e, password: p);
        final u = cred.user!;
        var n = u.displayName ?? e.split('@').first;
        var r = (await LocalDb.userById(u.uid))?['role'] as String? ?? 'reader';
        try {
          final d = await FirebaseFirestore.instance.collection('users').doc(u.uid).get();
          final m = d.data();
          if (m != null) {
            n = m['name'] ?? n;
            r = m['role'] ?? r;
          }
        } catch (_) {}
        await LocalDb.saveUser(u.uid, n, e, r, hash);
        _set(u.uid, n, e, _role(r));
        return null;
      } on FirebaseAuthException catch (ex) {
        if (ex.code != 'network-request-failed') return _msg(ex);
        // No connection: fall through to offline login below.
      } catch (_) {
        // Fall through to offline login.
      }
    }
    final row = await LocalDb.userByEmail(e);
    if (row == null || row['pass_hash'] != hash) {
      return Cloud.enabled
          ? 'Incorrect email or password. (Offline login only works after you have logged in once on this device.)'
          : 'Incorrect email or password.';
    }
    _set(row['id'] as String, row['name'] as String, e, _role(row['role'] as String));
    return null;
  }

  Future<void> signOut() async {
    if (Cloud.enabled) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    Store.remove('session');
    role = null;
    id = '';
    notifyListeners();
  }
}
