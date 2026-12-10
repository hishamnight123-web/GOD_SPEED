/// Reads mark lists, board results, outcomes and timetables from spreadsheets,
/// including the department workbook and Google Forms response exports.
library;

import '../attainment.dart';
import '../models.dart';
import 'sheets.dart';

String _at(List<String> row, int i) => i >= 0 && i < row.length ? row[i].trim() : '';

/// "12.0" -> "12"; keeps non-numbers as they are.
String _tidy(String s) {
  final n = num.tryParse(s);
  return n != null && n == n.roundToDouble() ? '${n.round()}' : s;
}

// The whole cell must be a name heading; "Name of Experiments" is not one.
final _nameHeader = RegExp(
    r"^(your\s*)?(student'?s?\s*)?(full\s*)?name(\s*of\s*(the\s*)?students?)?\s*(\(.*\))?\s*[:*]?$",
    caseSensitive: false);

bool _isName(String h) => _nameHeader.hasMatch(h.trim());

int _find(List<String> header, RegExp re) => header.indexWhere((h) => re.hasMatch(h.trim().toLowerCase()));

/// "8", "8.5" or a Google Forms quiz score like "8 / 10".
(num?, num?) parseMark(String s) {
  final m = RegExp(r'^\s*([\d.]+)\s*/\s*([\d.]+)\s*$').firstMatch(s);
  if (m != null) return (num.tryParse(m[1]!), num.tryParse(m[2]!));
  return (num.tryParse(s.trim()), null);
}

class MarkColumn {
  MarkColumn(this.index, this.title, this.max, this.co);
  final int index;
  final String title;
  num max;
  String co;
  bool include = true;
}

class MarksImport {
  MarksImport(this.sheetName, this.columns, this._rows);
  final String sheetName;
  final List<MarkColumn> columns;
  final List<(String, String, List<String>)> _rows;
  int get students => _rows.length;

  void applyTo(AttainmentData data) {
    final used = columns.where((c) => c.include).toList();
    data.assessments
      ..clear()
      ..addAll(used.map((c) => Assessment(c.title, c.co, c.max)));
    data.internal
      ..clear()
      ..addAll([
        for (final (roll, name, cells) in _rows)
          InternalRow(roll, name, [for (final c in used) parseMark(_at(cells, c.index)).$1]),
      ]);
  }
}

MarksImport? parseMarks(List<SheetData> sheets) {
  for (final sheet in sheets) {
    final rows = sheet.rows;
    for (var h = 0; h < rows.length && h < 30; h++) {
      final header = rows[h];
      final nameCol = header.indexWhere(_isName);
      if (nameCol < 0 || _find(header, RegExp(r'^grade')) >= 0) continue;
      final data = [
        for (var r = h + 1; r < rows.length; r++)
          if (_at(rows[r], nameCol).isNotEmpty) rows[r],
      ];
      if (data.isEmpty) continue;

      List<String>? labelled(String word) {
        for (var r = h - 1; r >= 0; r--) {
          if (rows[r].any((c) => c.trim().toLowerCase().startsWith(word))) return rows[r];
        }
        return null;
      }

      final maxRow = labelled('maximum marks');
      final coRow = labelled('course outcomes');
      final rollCol = _find(header, RegExp(r'^(sl\.?\s*)?(roll|no\b|no\.|sl)'));
      final skip = RegExp(r'roll|reg|phone|mobile|year|sem|^no\b|^no\.|^sl|time|email|class|batch|age\b');
      final width = data.fold<int>(header.length, (w, r) => r.length > w ? r.length : w);
      final columns = <MarkColumn>[];
      for (var c = 0; c < width; c++) {
        final title = _at(header, c);
        if (c == nameCol || c == rollCol || (maxRow == null && skip.hasMatch(title.toLowerCase()))) continue;
        num? max = maxRow == null ? null : num.tryParse(_at(maxRow, c));
        if (maxRow != null && max == null) continue;
        final marks = [for (final r in data) if (_at(r, c).isNotEmpty) parseMark(_at(r, c))];
        final numeric = marks.where((m) => m.$1 != null).length;
        if (numeric == 0 || numeric < marks.length * 0.7) continue;
        max ??= marks.map((m) => m.$2).whereType<num>().firstOrNull;
        max ??= num.tryParse(RegExp(r'\((\d+)').firstMatch(title)?[1] ?? '');
        max ??= 20;
        // The heading above a column ("TEST 1") often names it better.
        var name = title;
        for (var r = h - 1; r >= 0 && name.isEmpty; r--) {
          final t = _at(rows[r], c);
          if (t.isNotEmpty && num.tryParse(t) == null && !RegExp(r'^co\s*\d', caseSensitive: false).hasMatch(t)) name = t;
        }
        // A heading merged across two columns leaves the second one blank.
        if (name.isEmpty && columns.isNotEmpty && columns.last.index == c - 1) name = '${columns.last.title} 2';
        final coText = '${coRow == null ? '' : _at(coRow, c)} $title';
        final co = RegExp(r'co\s*(\d+)', caseSensitive: false).firstMatch(coText)?[1];
        columns.add(MarkColumn(c, name.isEmpty ? 'Assessment ${columns.length + 1}' : name, max,
            'CO${co ?? (columns.length % 4) + 1}'));
      }
      if (columns.isEmpty) continue;
      return MarksImport(sheet.name, columns, [
        for (var i = 0; i < data.length; i++)
          (
            rollCol < 0 || _at(data[i], rollCol).isEmpty ? '${i + 1}' : _tidy(_at(data[i], rollCol)),
            _at(data[i], nameCol),
            data[i]
          ),
      ]);
    }
  }
  return null;
}

List<BoardRow>? parseBoard(List<SheetData> sheets) {
  for (final sheet in sheets) {
    for (var h = 0; h < sheet.rows.length && h < 30; h++) {
      final header = sheet.rows[h];
      final name = header.indexWhere(_isName);
      final grade = _find(header, RegExp(r'^grade'));
      if (name < 0 || grade < 0) continue;
      final roll = _find(header, RegExp(r'^(roll|sl|no\b)'));
      final reg = _find(header, RegExp(r'^reg'));
      final app = _find(header, RegExp(r'^appear'));
      final out = <BoardRow>[];
      for (var r = h + 1; r < sheet.rows.length; r++) {
        final row = sheet.rows[r];
        final g = _at(row, grade).toUpperCase();
        final a = app < 0 ? 'P' : _at(row, app).toUpperCase();
        if (_at(row, name).isEmpty || (!grades.contains(g) && a != 'A')) continue;
        out.add(BoardRow(roll < 0 ? '${out.length + 1}' : _tidy(_at(row, roll)), _tidy(_at(row, reg)),
            _at(row, name), a, grades.contains(g) ? g : ''));
      }
      if (out.isNotEmpty) return out;
    }
  }
  return null;
}

List<Json>? parseOutcomes(List<SheetData> sheets) {
  final coCode = RegExp(r'^co\s*(\d+)$', caseSensitive: false);
  for (final sheet in sheets) {
    for (var h = 0; h < sheet.rows.length && h < 20; h++) {
      final header = sheet.rows[h];
      final code = _find(header, RegExp(r'^(co|code|course outcomes?)$'));
      final desc = _find(header, RegExp(r'desc|statement'));
      final title = _find(header, RegExp(r'^title|topic'));
      if (code < 0 || (desc < 0 && title < 0)) continue;
      final bloom = _find(header, RegExp(r'bloom|level'));
      final out = <Json>[];
      for (final row in sheet.rows.skip(h + 1)) {
        final m = coCode.firstMatch(_at(row, code));
        if (m == null) continue;
        out.add({
          'code': 'CO${m[1]}',
          if (title >= 0) 'title': _at(row, title),
          if (desc >= 0) 'description': _at(row, desc),
          if (bloom >= 0) 'bloom': _at(row, bloom),
        });
      }
      if (out.isNotEmpty) return out;
    }
  }
  return null;
}
