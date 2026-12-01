import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../state/library_state.dart';
import 'reader_screen.dart';

/// Main library (search + genre filter) or, with [shelfOnly], the offline shelf.
class LibraryScreen extends StatefulWidget {
  final bool shelfOnly;
  const LibraryScreen({super.key, this.shelfOnly = false});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _q = '';
  String _genre = 'All';

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryState>();
    final list = lib.books.where((b) {
      if (widget.shelfOnly) return lib.offline.contains(b.id);
      final hit = '${b.title} ${b.author}'.toLowerCase().contains(_q.toLowerCase());
      return hit && (_genre == 'All' || b.genre == _genre);
    }).toList();

    return Column(children: [
      if (!widget.shelfOnly)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(children: [
            TextField(
              decoration: const InputDecoration(hintText: 'Search by title or author', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v),
            ),
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final g in ['All', ...genres])
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
                    child: ChoiceChip(label: Text(g), selected: _genre == g, onSelected: (_) => setState(() => _genre = g)),
                  ),
              ]),
            ),
          ]),
        ),
      Expanded(
        child: list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    widget.shelfOnly ? 'Nothing downloaded yet. Tap Download on any book in the Library.' : 'No books match. Try another title or genre.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final card = BookCard(book: list[i]);
                  if (!widget.shelfOnly) return card;
                  // Swipe to remove a download from the offline library.
                  return Dismissible(
                    key: ValueKey(list[i].id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    onDismissed: (_) => lib.toggleDownload(list[i].id),
                    child: card,
                  );
                },
              ),
      ),
    ]);
  }
}

class BookCard extends StatelessWidget {
  final Book book;
  const BookCard({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryState>();
    final cs = Theme.of(context).colorScheme;
    final prog = lib.progress[book.id];
    final downloaded = lib.offline.contains(book.id);
    final pct = prog == null ? 0.0 : (prog[0] + 0.5) / book.chapters.length;
    void say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 62,
            height: 88,
            padding: const EdgeInsets.all(6),
            alignment: Alignment.bottomLeft,
            decoration: BoxDecoration(color: Color(coverColors[book.color]), borderRadius: const BorderRadius.horizontal(left: Radius.circular(4), right: Radius.circular(8))),
            child: Text(book.title, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(book.title, style: Theme.of(context).textTheme.titleMedium),
              Text('${book.author} · ${book.genre} · ${book.chapters.length} ch.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
              if (prog != null) Padding(padding: const EdgeInsets.only(top: 6), child: LinearProgressIndicator(value: pct.clamp(0, 1))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(
                  onPressed: () {
                    if (!lib.canOpen(book.id)) return say('This book is not downloaded. Go online to read it.');
                    Navigator.push(context, MaterialPageRoute(builder: (_) => ReaderScreen(book: book)));
                  },
                  child: Text(prog == null ? 'Read' : 'Continue'),
                ),
                OutlinedButton(
                  onPressed: () {
                    final err = lib.toggleDownload(book.id);
                    say(err ?? (lib.offline.contains(book.id) ? 'Downloaded for offline reading' : 'Removed from offline library'));
                  },
                  child: Text(downloaded ? 'Remove download' : 'Download'),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
