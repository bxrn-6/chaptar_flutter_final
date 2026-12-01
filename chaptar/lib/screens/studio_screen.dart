import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../state/auth_state.dart';
import '../state/library_state.dart';

class StudioScreen extends StatelessWidget {
  const StudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryState>();
    final auth = context.read<AuthState>();
    return Scaffold(
      body: lib.drafts.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No manuscripts yet. Start a new book to begin drafting.', textAlign: TextAlign.center)))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: lib.drafts.length,
              itemBuilder: (_, i) {
                final d = lib.drafts[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: Color(coverColors[d.color])),
                    title: Text(d.title.isEmpty ? 'Untitled' : d.title),
                    subtitle: Text('${d.chapters.length} chapter${d.chapters.length > 1 ? 's' : ''} · ${d.published ? 'Published' : 'Draft'}'),
                    trailing: IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => lib.deleteDraft(d)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(draft: d))),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New book'),
        onPressed: () {
          final d = lib.newDraft(auth.name);
          Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(draft: d)));
        },
      ),
    );
  }
}

class EditorScreen extends StatefulWidget {
  final Book draft;
  const EditorScreen({super.key, required this.draft});
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _title = TextEditingController(text: widget.draft.title);
  final _chTitle = TextEditingController();
  final _chText = TextEditingController();
  int _ci = 0;
  bool _preview = false;

  Book get d => widget.draft;
  Chapter get cur => d.chapters[_ci];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _chTitle.dispose();
    _chText.dispose();
    super.dispose();
  }

  void _load() {
    _chTitle.text = cur.title;
    _chText.text = cur.text;
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Author Studio'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: Text(lib.online ? 'Autosaved' : 'Saved on device', style: const TextStyle(fontSize: 12))),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Book title'), onChanged: (v) {
          d.title = v;
          lib.saveBook(d);
        }),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: d.genre,
          decoration: const InputDecoration(labelText: 'Genre'),
          items: [for (final g in genres) DropdownMenuItem(value: g, child: Text(g))],
          onChanged: (v) => setState(() {
            d.genre = v!;
            lib.saveBook(d);
          }),
        ),
        const SizedBox(height: 12),
        const Text('Cover colour'),
        const SizedBox(height: 6),
        Row(children: [
          for (var i = 0; i < coverColors.length; i++)
            GestureDetector(
              onTap: () => setState(() {
                d.color = i;
                lib.saveBook(d);
              }),
              child: Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: Color(coverColors[i]),
                  shape: BoxShape.circle,
                  border: Border.all(width: 3, color: d.color == i ? Theme.of(context).colorScheme.onSurface : Colors.transparent),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        const Text('Chapters (drag to reorder)'),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          onReorder: (o, n) => setState(() {
            final selected = cur;
            if (n > o) n--;
            d.chapters.insert(n, d.chapters.removeAt(o));
            _ci = d.chapters.indexOf(selected);
            lib.saveBook(d);
          }),
          children: [
            for (var i = 0; i < d.chapters.length; i++)
              ListTile(
                key: ObjectKey(d.chapters[i]),
                dense: true,
                selected: i == _ci,
                title: Text(d.chapters[i].title.isEmpty ? 'Untitled chapter' : d.chapters[i].title),
                leading: const Icon(Icons.drag_handle),
                onTap: () => setState(() {
                  _ci = i;
                  _load();
                }),
              ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add chapter'),
            onPressed: () => setState(() {
              d.chapters.add(Chapter('Chapter ${d.chapters.length + 1}', ''));
              _ci = d.chapters.length - 1;
              _load();
              lib.saveBook(d);
            }),
          ),
        ),
        TextField(controller: _chTitle, decoration: const InputDecoration(labelText: 'Chapter title'), onChanged: (v) {
          cur.title = v;
          lib.saveBook(d);
          setState(() {});
        }),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('Write')), ButtonSegment(value: true, label: Text('Preview'))],
          selected: {_preview},
          onSelectionChanged: (s) => setState(() => _preview = s.first),
        ),
        const SizedBox(height: 10),
        if (_preview)
          Container(
            constraints: const BoxConstraints(minHeight: 240),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
            child: MarkdownBody(
              data: cur.text.isEmpty ? '_Nothing to preview yet._' : cur.text,
              styleSheet: MarkdownStyleSheet(p: GoogleFonts.literata(fontSize: 16, height: 1.6)),
            ),
          )
        else
          TextField(
            controller: _chText,
            minLines: 10,
            maxLines: null,
            style: GoogleFonts.literata(height: 1.6),
            decoration: const InputDecoration(hintText: 'Start writing. Use **bold**, *italic* and a blank line between paragraphs.'),
            onChanged: (v) {
              cur.text = v;
              lib.saveBook(d); // instant local persistence on every keystroke
            },
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            final err = d.published ? lib.unpublish(d) : lib.publish(d);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? (d.published ? 'Published to the Chaptar library' : 'Moved back to drafts'))));
          },
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(d.published ? 'Unpublish (back to draft)' : 'Publish to Chaptar')),
        ),
      ]),
    );
  }
}
