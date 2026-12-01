import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../state/library_state.dart';
import '../state/reader_settings.dart';

/// Splits [text] into pages that fit [w] x [h], chapter by chapter, so a whole
/// book is never laid out at once (lazy pagination keeps memory low).
List<String> paginate(String text, TextStyle style, double w, double h) {
  final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout(maxWidth: w);
  final pages = <String>[];
  var start = 0;
  var used = 0.0;
  for (final m in tp.computeLineMetrics()) {
    if (used + m.height > h && used > 0) {
      final off = tp.getPositionForOffset(Offset(1, m.baseline - m.ascent + 1)).offset;
      pages.add(text.substring(start, off).trimRight());
      start = off;
      used = 0;
    }
    used += m.height;
  }
  pages.add(text.substring(start).trimRight());
  tp.dispose();
  return pages;
}

class ReaderScreen extends StatefulWidget {
  final Book book;
  const ReaderScreen({super.key, required this.book});
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late int _ch;
  int _page = 0;
  bool _toEnd = false;
  List<String> _pages = [''];
  String _key = '';
  PageController? _pc;
  double _baseSize = 18;
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    final p = context.read<LibraryState>().progress[widget.book.id];
    _ch = (p?[0] ?? 0).clamp(0, widget.book.chapters.length - 1);
    _page = p?[1] ?? 0;
  }

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  String _plain(String s) => s.replaceAll('**', '').replaceAll('*', '').replaceAll(RegExp(r'^# ', multiLine: true), '');

  void _next() {
    if (_page < _pages.length - 1) {
      _pc?.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    } else if (_ch < widget.book.chapters.length - 1) {
      setState(() {
        _ch++;
        _page = 0;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You reached the end of the book.')));
    }
  }

  void _prev() {
    if (_page > 0) {
      _pc?.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    } else if (_ch > 0) {
      setState(() {
        _ch--;
        _toEnd = true;
      });
    }
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Consumer<ReaderSettings>(
        builder: (_, st, __) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SegmentedButton<String>(
              segments: [for (final e in readerThemes.entries) ButtonSegment(value: e.key, label: Text(e.value.label, style: const TextStyle(fontSize: 12)))],
              selected: {st.themeKey},
              onSelectionChanged: (s) => st.update(themeKey: s.first),
            ),
            Text('Text size: ${st.size.round()}'),
            Slider(value: st.size, min: 14, max: 30, divisions: 16, onChanged: (v) => st.update(size: v)),
            Text('Line spacing: ${st.line.toStringAsFixed(1)}'),
            Slider(value: st.line, min: 1.3, max: 2.2, divisions: 9, onChanged: (v) => st.update(line: v)),
            Text('Margins: ${st.margin.round()}'),
            Slider(value: st.margin, min: 8, max: 48, divisions: 20, onChanged: (v) => st.update(margin: v)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<ReaderSettings>();
    final lib = context.watch<LibraryState>();
    final book = widget.book;
    final chapter = book.chapters[_ch];
    final markKey = '${book.id}:$_ch:$_page';
    final marked = lib.marks.contains(markKey);

    return Scaffold(
      backgroundColor: st.theme.bg,
      appBar: AppBar(
        backgroundColor: st.theme.bg,
        foregroundColor: st.theme.fg,
        title: Text(book.title, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Bookmark this page',
            icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(lib.toggleMark(markKey) ? 'Bookmarked' : 'Bookmark removed'))),
          ),
          IconButton(tooltip: 'Reading settings', icon: const Icon(Icons.text_fields), onPressed: _openSettings),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: LayoutBuilder(builder: (_, box) {
              final w = box.maxWidth - 2 * st.margin;
              final h = box.maxHeight - 16;
              final style = GoogleFonts.literata(fontSize: st.size, height: st.line, color: st.theme.fg);
              final key = '$_ch|${st.size}|${st.line}|${st.margin}|${w.round()}|${h.round()}';
              if (key != _key) {
                _key = key;
                _pages = paginate('${chapter.title}\n\n${_plain(chapter.text)}', style, w, h);
                final target = _toEnd ? _pages.length - 1 : _page.clamp(0, _pages.length - 1);
                _toEnd = false;
                _page = target;
                final old = _pc;
                WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
                _pc = PageController(initialPage: target);
              }
              // Pinch-to-zoom text scaling (two fingers); one finger turns pages.
              return GestureDetector(
                onScaleStart: (_) {
                  _baseSize = st.size;
                  _scale = 1;
                },
                onScaleUpdate: (d) => _scale = d.scale,
                onScaleEnd: (_) {
                  if ((_scale - 1).abs() > 0.08) st.update(size: (_baseSize * _scale).clamp(14, 30).toDouble());
                },
                child: PageView.builder(
                  key: ValueKey(_key),
                  controller: _pc,
                  itemCount: _pages.length,
                  onPageChanged: (i) {
                    setState(() => _page = i);
                    lib.saveProgress(book.id, _ch, i);
                  },
                  itemBuilder: (_, i) => Padding(
                    padding: EdgeInsets.symmetric(horizontal: st.margin, vertical: 8),
                    child: Text(_pages[i], style: style),
                  ),
                ),
              );
            }),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(onPressed: _prev, child: Text('Previous', style: TextStyle(color: st.theme.fg))),
              Text('Ch. ${_ch + 1}/${book.chapters.length} · Page ${_page + 1}/${_pages.length}', style: TextStyle(color: st.theme.fg, fontSize: 13)),
              TextButton(onPressed: _next, child: Text('Next', style: TextStyle(color: st.theme.fg))),
            ]),
          ),
        ]),
      ),
    );
  }
}
