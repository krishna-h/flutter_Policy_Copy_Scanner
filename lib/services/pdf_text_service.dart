import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Step 2: extract the embedded text layer from a PDF.
///
/// Policy schedules are mostly tables, and the raw text stream often lists
/// a value before its label or far away from it. So the text is rebuilt from
/// word positions: words on the same visual row become one line, read left to
/// right, with a TAB between table cells. This yields lines like
/// "Policy No.\tD246798485 / 09012026\tInvoice No.\tIA232376545".
class PdfTextService {
  Future<String> extractText(String path) async {
    final bytes = await File(path).readAsBytes();
    final document = PdfDocument(inputBytes: bytes);
    try {
      final extractor = PdfTextExtractor(document);
      try {
        final layout = _layoutText(extractor.extractTextLines());
        if (layout.trim().isNotEmpty) return layout;
      } catch (_) {
        // Fall back to the plain text stream below.
      }
      return extractor.extractText();
    } finally {
      document.dispose();
    }
  }

  String _layoutText(List<TextLine> lines) {
    final words = <_Word>[];
    for (final line in lines) {
      for (final w in line.wordCollection) {
        final t = w.text.trim();
        if (t.isEmpty) continue;
        final b = w.bounds;
        // Skip rotated watermark text: its words are taller than wide
        // or have a box far bigger than the font size.
        if (b.height > w.fontSize * 2.5 && b.height > b.width) continue;
        if (_isRotated(w)) continue;
        words.add(_Word(line.pageIndex, t, b.left, b.right, b.top, b.bottom,
            w.fontSize));
      }
    }
    words.sort((a, b) {
      final p = a.page.compareTo(b.page);
      if (p != 0) return p;
      final y = a.centerY.compareTo(b.centerY);
      return y != 0 ? y : a.left.compareTo(b.left);
    });

    // Group words into rows by vertical centre.
    final rows = <List<_Word>>[];
    for (final w in words) {
      final last = rows.isEmpty ? null : rows.last;
      if (last != null &&
          last.first.page == w.page &&
          (w.centerY - _rowCenter(last)).abs() <= w.height * 0.5) {
        last.add(w);
      } else {
        rows.add([w]);
      }
    }

    final out = StringBuffer();
    int? page;
    for (final row in rows) {
      if (page != null && row.first.page != page) out.writeln();
      page = row.first.page;
      row.sort((a, b) => a.left.compareTo(b.left));
      final sb = StringBuffer(row.first.text);
      for (var i = 1; i < row.length; i++) {
        final gap = row[i].left - row[i - 1].right;
        final size = row[i].size > 0 ? row[i].size : row[i].height;
        // Wide gap = new table cell.
        sb.write(gap > size * 1.2 ? '\t' : ' ');
        sb.write(row[i].text);
      }
      out.writeln(sb.toString());
    }
    return out.toString();
  }

  /// Diagonal watermark words have glyphs that climb or fall across the word.
  bool _isRotated(TextWord w) {
    final g = w.glyphs.where((g) => g.text.trim().isNotEmpty).toList();
    if (g.length < 2) return false;
    final first = g.first.bounds, last = g.last.bounds;
    final dy = (last.center.dy - first.center.dy).abs();
    final dx = (last.center.dx - first.center.dx).abs();
    return dy > first.height * 0.5 && dy > dx * 0.2;
  }

  double _rowCenter(List<_Word> row) =>
      row.map((w) => w.centerY).reduce((a, b) => a + b) / row.length;

  /// A scanned PDF has little or no real text, so OCR is needed.
  bool needsOcr(String text) {
    final meaningful = text.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return meaningful.length < 50;
  }
}

class _Word {
  _Word(this.page, this.text, this.left, this.right, this.top, this.bottom,
      this.size);
  final int page;
  final String text;
  final double left, right, top, bottom, size;
  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}
