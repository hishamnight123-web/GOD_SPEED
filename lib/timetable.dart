/// The department timetable in the layout of the college's printed sheet: one row per
/// class group (S2, S4, S6…) under each day, one column per period, and cells that can
/// span several periods or several rows (a lab, a lunch break).
library;

import 'dart:typed_data';

import 'io/sheets.dart';
import 'models.dart';

class TtColumn {
  const TtColumn(this.label, this.time);
  final String label, time;
  Json toJson() => {'label': label, 'time': time};
  bool get isBreak => RegExp(r'break|lunch', caseSensitive: false).hasMatch('$label $time');
}

class TtRow {
  const TtRow(this.day, this.group);
  final String day, group;
  Json toJson() => {'day': day, 'group': group};
}

/// A block of the grid. [r] and [c] are its first row and column; it covers [rs] rows and [cs] columns.
class TtCell {
  TtCell(this.r, this.c, this.text, {this.rs = 1, this.cs = 1});
  final int r, c, rs, cs;
  final String text;
  TtCell withText(String t) => TtCell(r, c, t, rs: rs, cs: cs);
  bool covers(int row, int col) => row >= r && row < r + rs && col >= c && col < c + cs;
  Json toJson() => {'r': r, 'c': c, 'rs': rs, 'cs': cs, 't': text};
  bool get isBreak => RegExp(r'^\s*(lunch|break)', caseSensitive: false).hasMatch(text);
}

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
const _defaultColumns = [
  TtColumn('1', '9-10'),
  TtColumn('2', '10-11'),
  TtColumn('BREAK', ''),
  TtColumn('3', '11.10-12.10'),
  TtColumn('', '12.10 - 1'),
  TtColumn('4', '1 - 2'),
  TtColumn('5', '2 - 3'),
  TtColumn('6', '3 - 4'),
];

/// Row fills, in the colours of the printed sheet. Further groups repeat from the start.
const groupFills = [0xFFFFEB00, 0xFF00E5FF, 0xFF2BD64A, 0xFFFFB74D, 0xFFE1BEE7, 0xFFBCAAA4];

class Timetable {
  Timetable({required this.heading, required this.columns, required this.rows, required this.cells, this.notes = ''});

  /// Up to three lines above the grid: college, department, and the title banner.
  final List<String> heading;
  final List<TtColumn> columns;
  final List<TtRow> rows;
  final List<TtCell> cells;
  final String notes;

  bool get isEmpty => cells.every((c) => c.text.trim().isEmpty || c.isBreak);

  /// An empty sheet with Monday to Friday, three class groups a day and the usual periods.
  factory Timetable.blank({required String college, required String department, required String year}) {
    final cells = <TtCell>[];
    const groups = ['S2', 'S4', 'S6'];
    for (var d = 0; d < _weekdays.length; d++) {
      cells.add(TtCell(d * 3, 4, 'LUNCH BREAK', rs: 3));
    }
    return Timetable(
      heading: [
        if (college.isNotEmpty) college.toUpperCase(),
        if (department.isNotEmpty) 'Department of $department',
        '$year Even Semester Time Table',
      ],
      columns: _defaultColumns,
      rows: [
        for (final d in _weekdays)
          for (final g in groups) TtRow(d, g)
      ],
      cells: cells,
    );
  }

  factory Timetable.fromJson(Json j) => Timetable(
        heading: [for (final h in (j['heading'] as List? ?? const [])) '$h'],
        columns: [
          for (final c in (j['columns'] as List? ?? const [])) TtColumn('${(c as Map)['label'] ?? ''}', '${c['time'] ?? ''}')
        ],
        rows: [for (final r in (j['rows'] as List? ?? const [])) TtRow('${(r as Map)['day']}', '${r['group'] ?? ''}')],
        cells: [
          for (final c in (j['cells'] as List? ?? const []))
            TtCell(asNum((c as Map)['r'])!.toInt(), asNum(c['c'])!.toInt(), '${c['t'] ?? ''}',
                rs: asNum(c['rs'])?.toInt() ?? 1, cs: asNum(c['cs'])?.toInt() ?? 1)
        ],
        notes: '${j['notes'] ?? ''}',
      );

  Json toJson() => {
        'heading': heading,
        'columns': [for (final c in columns) c.toJson()],
        'rows': [for (final r in rows) r.toJson()],
        'cells': [for (final c in cells) c.toJson()],
        'notes': notes,
      };

  TtCell? cellAt(int row, int col) {
    for (final c in cells) {
      if (c.covers(row, col)) return c;
    }
    return null;
  }

  /// Sets the text of the block at this position. An empty text removes the block.
  Timetable withText(int row, int col, String text) {
    final at = cellAt(row, col);
    final next = [
      for (final c in cells)
        if (c != at) c,
    ];
    if (text.trim().isNotEmpty) next.add(at?.withText(text.trim()) ?? TtCell(row, col, text.trim()));
    return Timetable(heading: heading, columns: columns, rows: rows, cells: next, notes: notes);
  }

  /// Break and lunch columns are drawn narrow.
  bool narrow(int col) {
    if (columns[col].isBreak) return true;
    return cells.any((c) => c.c == col && c.cs == 1 && c.isBreak);
  }
}

/// The printed sheet, written out as cells for the demo.
Timetable demoTimetable({required String college, required String department, required String year}) {
  const groups = ['S2', 'S4', 'S6'];
  const spec = [
    // Monday
    ['0:1:CHEMISTRY|1:3:CHEMISTRY LAB|5:1:PIC|6:2:FEEE', '0:4:OOP LAB(mmv,sk,ss)|5:1:OOP (mmv)|6:2:MINOR PROJECT(sk,mmv,evs)', '0:4:MAJOR PROJECT(vk,evs,ssn)|5:3:EH LAB(ssn,smp)'],
    // Tuesday
    ['0:1:PIC|1:1:PIC|3:1:FEEE(vk)|5:3:FEEE LAB(vk,ssn)', '0:1:CN-II(ssn)|1:1:CN-II(ssn)|3:1:CSIKS(evs)|5:1:CSIKS(evs)|6:2:MINOR PROJECT(sk,mmv,evs)', '0:4:PSD LAB(ss,mmv,smp)|5:1:PSD LAB(ss)|6:2:DBMS(smp)'],
    // Wednesday
    ['0:1:MATHS|1:1:ESE|3:1:MATHS|5:3:ESE/ MATHS', '0:1:OOP (mmv)|1:1:OOP (mmv)|3:1:ESRTOS(ss)|5:3:CHLAB-II(ssn/smp)', '0:4:DBMS LAB(smp,sk,vk)|5:1:EAS(ss)|6:2:OPEN ELECTIVE(sk)'],
    // Thursday
    ['0:4:WORKSHOP PRACTICE|5:3:PIC LAB(sk,mmv)', '0:4:CHLAB-II / NA LAB-1(ssn/smp)|5:1:CN-II(ssn)|6:1:ESRTOS(ss)|7:1:ESRTOS(ss)', '0:1:EAS(ss)|1:1:EAS(ss)|3:1:IC(evs)|5:3:MAJOR PROJECT(vk,evs,ssn)'],
    // Friday
    ['0:2:MATHS|3:2:CHEMISTRY|6:2:ESE', '0:1:ESRTOS(ss)|1:1:CN-II(ss)|3:1:OOP(mmv)|4:1:ES LAB(ss,vk)|6:2:ES LAB(ss,vk)', '0:1:DBMS(smp)|1:1:DBMS(smp)|3:1:EAS(ss)|4:1:IC(evs)|6:2:OPEN ELECTIVE(sk)'],
  ];
  final cells = <TtCell>[TtCell(0, 4, 'LUNCH BREAK', rs: 12), TtCell(12, 5, 'LUNCH BREAK', rs: 3)];
  for (var d = 0; d < spec.length; d++) {
    for (var g = 0; g < groups.length; g++) {
      for (final part in spec[d][g].split('|')) {
        final p = part.split(':');
        cells.add(TtCell(d * 3 + g, int.parse(p[0]), p.sublist(2).join(':'), cs: int.parse(p[1])));
      }
    }
  }
  return Timetable(
    heading: [college.toUpperCase(), 'Department of $department', '$year Even Semester Time Table'],
    columns: _defaultColumns,
    rows: [
      for (final d in _weekdays)
        for (final g in groups) TtRow(d, g)
    ],
    cells: cells,
    notes: 'ESE ... Environmental Sustainability and Ethics',
  );
}

// ---------------------------------------------------------------- Excel

const _bannerFill = 'FFFF00FF', _headFill = 'FFEDEDED';
String _hex(int argb) => argb.toRadixString(16).toUpperCase().padLeft(8, '0');

/// The Excel sheet teachers fill in. Same layout as the picture: heading lines, a header
/// with the period numbers and times, then Day | Class | one column per period.
/// Merged cells keep their span, so a lab can run over several periods.
Uint8List timetableWorkbook(Timetable t) {
  final nCols = t.columns.length, width = nCols + 2;
  final rows = <List<Object?>>[];
  final merges = <List<int>>[];
  final heights = <int, double>{};
  List<Object?> blankRow() => List<Object?>.filled(width, null);

  for (var i = 0; i < t.heading.length; i++) {
    final isBanner = i == t.heading.length - 1 && t.heading.length >= 3;
    final row = blankRow();
    for (var c = 0; c < width; c++) {
      row[c] = Styled(c == 0 ? t.heading[i] : null,
          bold: true, center: true, border: true, wrap: false, fill: isBanner ? _bannerFill : null);
    }
    rows.add(row);
    merges.add([i, 0, i, width - 1]);
    heights[i] = 24;
  }
  final h = rows.length;
  final labels = blankRow(), times = blankRow();
  Styled head(Object? v) => Styled(v, bold: true, center: true, border: true, fill: _headFill);
  labels[0] = head('Day');
  labels[1] = head('Class');
  times[0] = head(null);
  times[1] = head(null);
  for (var c = 0; c < nCols; c++) {
    labels[c + 2] = head(t.columns[c].label);
    times[c + 2] = head(t.columns[c].time);
  }
  rows..add(labels)..add(times);
  merges..add([h, 0, h + 1, 0])..add([h, 1, h + 1, 1]);

  final first = rows.length;
  var group = 0;
  String? lastDay;
  for (var r = 0; r < t.rows.length; r++) {
    if (t.rows[r].day != lastDay) group = 0;
    final row = blankRow();
    final fill = _hex(groupFills[group % groupFills.length]);
    row[0] = Styled(t.rows[r].day != lastDay ? t.rows[r].day : null, bold: true, center: true, border: true);
    row[1] = Styled(t.rows[r].group, bold: true, center: true, border: true, fill: fill);
    for (var c = 0; c < nCols; c++) {
      final cell = t.cellAt(r, c);
      final plain = cell != null && cell.isBreak;
      row[c + 2] = Styled(cell != null && cell.r == r && cell.c == c ? cell.text : null,
          center: true, border: true, fill: plain ? null : fill);
    }
    rows.add(row);
    heights[first + r] = 36;
    lastDay = t.rows[r].day;
    group++;
  }
  // Merge the day name down its rows, then each multi-period block.
  var start = 0;
  for (var r = 1; r <= t.rows.length; r++) {
    if (r == t.rows.length || t.rows[r].day != t.rows[start].day) {
      if (r - start > 1) merges.add([first + start, 0, first + r - 1, 0]);
      start = r;
    }
  }
  for (final c in t.cells) {
    if ((c.rs > 1 || c.cs > 1) && c.r + c.rs <= t.rows.length && c.c + c.cs <= nCols) {
      merges.add([first + c.r, c.c + 2, first + c.r + c.rs - 1, c.c + c.cs + 1]);
    }
  }
  final notes = blankRow();
  notes[0] = Styled('Notes', bold: true, border: true);
  notes[1] = Styled(t.notes, border: true);
  for (var c = 2; c < width; c++) {
    notes[c] = const Styled(null, border: true);
  }
  rows.add(notes);
  merges.add([rows.length - 1, 1, rows.length - 1, width - 1]);

  return writeXlsx({
    'Timetable': rows
  }, layouts: {
    'Timetable': SheetLayout(merges: merges, heights: heights, widths: {
      0: 14,
      1: 8,
      for (var c = 0; c < nCols; c++) c + 2: t.narrow(c) ? 11 : 18,
    }),
  });
}

/// Reads the sheet made by [timetableWorkbook] (or a CSV of the same layout).
/// Returns null when the Day / Class header is not found.
Timetable? parseTimetable(List<SheetData> sheets) {
  for (final sheet in sheets) {
    final grid = sheet.rows;
    String at(int r, int c) => r < grid.length && c < grid[r].length ? grid[r][c].trim() : '';
    final h = [for (var r = 0; r < grid.length && r < 30; r++) r].indexWhere((r) => at(r, 0).toLowerCase() == 'day');
    if (h < 0) continue;

    var nCols = 0;
    for (final r in [h, h + 1]) {
      if (r >= grid.length) continue;
      for (var c = grid[r].length - 1; c >= 2; c--) {
        if (grid[r][c].trim().isNotEmpty) {
          if (c - 1 > nCols) nCols = c - 1;
          break;
        }
      }
    }
    if (nCols == 0) continue;
    final columns = [for (var c = 0; c < nCols; c++) TtColumn(at(h, c + 2), at(h + 1, c + 2))];
    final heading = [
      for (var r = 0; r < h; r++)
        if (at(r, 0).isNotEmpty) at(r, 0)
    ];

    // Top-left corner -> span, and every covered cell.
    final span = <int, List<int>>{};
    final covered = <int>{};
    int key(int r, int c) => r * 1000 + c;
    for (final m in sheet.merges) {
      span[key(m[0], m[1])] = [m[2] - m[0] + 1, m[3] - m[1] + 1];
      for (var r = m[0]; r <= m[2]; r++) {
        for (var c = m[1]; c <= m[3]; c++) {
          if (r != m[0] || c != m[1]) covered.add(key(r, c));
        }
      }
    }

    final rows = <TtRow>[];
    final cells = <TtCell>[];
    var day = '';
    var notes = '';
    for (var r = h + 2; r < grid.length; r++) {
      final a = at(r, 0);
      if (RegExp(r'^notes?\b', caseSensitive: false).hasMatch(a)) {
        notes = [for (var c = 1; c < grid[r].length; c++) if (at(r, c).isNotEmpty) at(r, c)].join(' ');
        break;
      }
      if (a.isNotEmpty) day = _dayName(a);
      final group = at(r, 1);
      final texts = [for (var c = 0; c < nCols; c++) at(r, c + 2)];
      if (day.isEmpty || (group.isEmpty && texts.every((t) => t.isEmpty) && !covered.contains(key(r, 2)))) continue;
      final row = rows.length;
      rows.add(TtRow(day, group));
      for (var c = 0; c < nCols; c++) {
        final k = key(r, c + 2);
        if (covered.contains(k) || texts[c].isEmpty) continue;
        final s = span[k];
        cells.add(TtCell(row, c, texts[c], rs: s?[0] ?? 1, cs: (s?[1] ?? 1).clamp(1, nCols - c)));
      }
    }
    if (rows.isEmpty) continue;
    // Row spans were counted in sheet rows; skipped blank rows would shift them, so clamp.
    final fixed = [
      for (final c in cells) TtCell(c.r, c.c, c.text, rs: c.rs.clamp(1, rows.length - c.r), cs: c.cs)
    ];
    return Timetable(heading: heading, columns: columns, rows: rows, cells: fixed, notes: notes);
  }
  return null;
}

String _dayName(String text) {
  final low = text.toLowerCase();
  for (final d in [..._weekdays, 'Saturday', 'Sunday']) {
    if (low.length >= 3 && d.toLowerCase().startsWith(low.substring(0, 3))) return d;
  }
  return text;
}
