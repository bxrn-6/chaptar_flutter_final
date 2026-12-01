import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart'; // created by `flutterfire configure`

class Cloud {
  static bool enabled = false;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      enabled = true;
    } catch (e) {
      debugPrint('Firebase init failed: $e');
    }
  }
}

Map<String, dynamic> bookRowToCloud(Map<String, Object?> r) => {
      'ownerId': r['owner_id'],
      'title': r['title'],
      'author': r['author'],
      'genre': r['genre'],
      'color': r['color'],
      'published': r['published'] == 1,
      'chapters': jsonDecode(r['chapters'] as String),
      'updatedAt': r['updated_at'],
      'deleted': r['deleted'] == 1,
    };

Map<String, dynamic> progressRowToCloud(Map<String, Object?> r) => {
      'chapter': r['chapter'],
      'page': r['page'],
      'marks': jsonDecode(r['marks'] as String),
      'updatedAt': r['updated_at'],
    };
