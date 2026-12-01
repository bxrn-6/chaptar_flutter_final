import 'package:flutter/material.dart';
import 'store.dart';

class ReaderTheme {
  final String label;
  final Color bg;
  final Color fg;
  const ReaderTheme(this.label, this.bg, this.fg);
}

const readerThemes = {
  'paper': ReaderTheme('Paper White', Color(0xFFFFFFFF), Color(0xFF1B2340)),
  'sepia': ReaderTheme('Sepia', Color(0xFFF1E4C8), Color(0xFF4A3820)),
  'dark': ReaderTheme('Dark', Color(0xFF12162A), Color(0xFFD7DAEA)),
};

/// Drives instant theme switching in the reader via Provider.
class ReaderSettings extends ChangeNotifier {
  String themeKey = 'paper';
  double size = 18;
  double line = 1.7;
  double margin = 22;

  ReaderSettings() {
    final s = Store.read('reader');
    if (s != null) {
      themeKey = s['theme'];
      size = (s['size'] as num).toDouble();
      line = (s['line'] as num).toDouble();
      margin = (s['margin'] as num).toDouble();
    }
  }

  ReaderTheme get theme => readerThemes[themeKey]!;

  void update({String? themeKey, double? size, double? line, double? margin}) {
    this.themeKey = themeKey ?? this.themeKey;
    this.size = size ?? this.size;
    this.line = line ?? this.line;
    this.margin = margin ?? this.margin;
    Store.write('reader', {'theme': this.themeKey, 'size': this.size, 'line': this.line, 'margin': this.margin});
    notifyListeners();
  }
}
