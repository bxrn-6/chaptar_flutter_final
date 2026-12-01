import 'dart:convert';

enum Role { reader, writer, both }

const genres = ['Fiction', 'Academic', 'Web novel'];
const coverColors = [0xFF2F6F62, 0xFF5B4B8A, 0xFFB5523B, 0xFF2D5D8A, 0xFF8A6A2D];

class Chapter {
  String title;
  String text;
  Chapter(this.title, this.text);
  Map<String, dynamic> toJson() => {'t': title, 'x': text};
  factory Chapter.fromJson(Map m) => Chapter(m['t'] as String, m['x'] as String);
}

class Book {
  final String id;
  String ownerId;
  String title;
  String author;
  String genre;
  int color;
  bool published;
  int updatedAt;
  List<Chapter> chapters;

  Book({
    required this.id,
    this.ownerId = '',
    required this.title,
    required this.author,
    required this.genre,
    this.color = 0,
    this.published = false,
    this.updatedAt = 0,
    List<Chapter>? chapters,
  }) : chapters = chapters ?? [];

  factory Book.fromRow(Map<String, Object?> r) => Book(
        id: r['id'] as String,
        ownerId: r['owner_id'] as String,
        title: r['title'] as String,
        author: r['author'] as String,
        genre: r['genre'] as String,
        color: r['color'] as int,
        published: (r['published'] as int) == 1,
        updatedAt: r['updated_at'] as int,
        chapters: (jsonDecode(r['chapters'] as String) as List).map((c) => Chapter.fromJson(c as Map)).toList(),
      );

  Map<String, Object?> toRow({int dirty = 0}) => {
        'id': id,
        'owner_id': ownerId,
        'title': title,
        'author': author,
        'genre': genre,
        'color': color,
        'published': published ? 1 : 0,
        'chapters': jsonEncode(chapters.map((c) => c.toJson()).toList()),
        'updated_at': updatedAt,
        'dirty': dirty,
        'deleted': 0,
      };
}
