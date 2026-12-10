/// Builds the CO-PO attainment workbook in the layout of the department's sheet,
/// with live formulas, and the blank mark and result templates.
library;

import 'dart:typed_data';

import '../attainment.dart';
import '../models.dart';
import 'sheets.dart';

class ReportInfo {
  ReportInfo({required this.college, required this.department, required this.term, required this.teacher});
  final String college, department, term, teacher;
}

// Colours taken from the department workbook.
const _cyan = 'FF00FFFF';
const _lightCyan = 'FFCCF2FF';
const _purple = 'FFD9C3F0';
const _magenta = 'FFFF66FF';
const _yellow = 'FFFFFF00';
const _blue = 'FF9DC3E6';
const _green = 'FFA9D08E';
const _lime = 'FFCCFF33';
const _orange = 'FFFFC000';
const _lavender = 'FFE4DFEC';
const _sky = 'FFDDEBF7';
const _blueText = 'FF1F4E9C';
const _redText = 'FFFF0000';

/// Where the TARGET sheet keeps the numbers every other sheet's formulas read.
const _tPass = r'TARGET!$C$9';
const _tInternal = [r'TARGET!$C$10', r'TARGET!$C$11', r'TARGET!$C$12'];
const _tBoard = [r'TARGET!$C$14', r'TARGET!$C$15', r'TARGET!$C$16'];

/// A sheet built cell by cell, with merged boxes.
class _Grid {
  final _cells = <int, Map<int, Object?>>{};
  final merges = <List<int>>[];
  final widths = <int, double>{};
  final heights = <int, double>{};

  void box(int r1, int c1, int r2, int c2, Object? v,
      {bool bold = false,
      String? fill,
      bool center = true,
      bool border = true,
      String? color,
      int? size,
      bool wrap = true,
      int? fmt}) {
    for (var r = r1; r <= r2; r++) {
      for (var c = c1; c <= c2; c++) {
        (_cells[r] ??= {})[c] = Styled(r == r1 && c == c1 ? v : null,
            bold: bold, fill: fill, center: center, border: border, color: color, size: size, wrap: wrap, fmt: fmt);
      }
    }
    if (r2 > r1 || c2 > c1) merges.add([r1, c1, r2, c2]);
  }

  void cell(int r, int c, Object? v,
          {bool bold = false, String? fill, bool center = true, bool border = true, int? fmt, bool wrap = true}) =>
      box(r, c, r, c, v, bold: bold, fill: fill, center: center, border: border, fmt: fmt, wrap: wrap);

  List<List<Object?>> get rows {
    final last = _cells.keys.fold<int>(-1, (a, b) => b > a ? b : a);
    return [
      for (var r = 0; r <= last; r++)
        () {
          final m = _cells[r] ?? const {};
          final width = m.keys.fold<int>(-1, (a, b) => b > a ? b : a) + 1;
          return [for (var c = 0; c < width; c++) m[c]];
        }()
    ];
  }

  SheetLayout get layout => SheetLayout(merges: merges, widths: widths, heights: heights);
}

/// College, department and sheet title across [lastCol] columns, then the course line.
void _heading(_Grid g, ReportInfo info, Subject subject, String title, int lastCol) {
  g.box(0, 0, 0, lastCol, info.college, bold: true, border: false, size: 14, wrap: false);
  g.box(1, 0, 1, lastCol, 'DEPARTMENT OF ${info.department.toUpperCase()}',
      bold: true, border: false, color: _blueText, size: 12, wrap: false);
  g.box(2, 0, 2, lastCol, title, bold: true, border: false, color: _redText, wrap: false);
  g.box(
      3,
      0,
      3,
      lastCol,
      'Course: ${subject.name} (${subject.code})    Semester: ${subject.semester}    Term: ${info.term}'
      '${info.teacher.isEmpty ? '' : '    Faculty: ${info.teacher}'}',
      border: false,
      center: false,
      wrap: false);
}

String _levelFormula(String p, List<String> cuts) => 'IF($p>=${cuts[2]},3,IF($p>=${cuts[1]},2,IF($p>=${cuts[0]},1,0)))';

/// [uploaded] holds the ids of the course file items that have at least one document.
Uint8List attainmentWorkbook(
    ReportInfo info, Subject subject, List<CourseItem> items, Set<String> uploaded, List<Outcome> outcomes, AttainmentData d) {
  final theory = !subject.isLab;

  // ---- Index ----------------------------------------------------------------------------
  final index = _Grid();
  index.box(0, 0, 0, 2, info.college, bold: true, border: false, size: 14);
  index.box(1, 0, 1, 2, 'COURSE FILE - INDEX (${theory ? 'THEORY' : 'PRACTICAL'})', bold: true, border: false, color: _redText);
  index.box(2, 0, 2, 2, 'Course: ${subject.name} (${subject.code})', border: false, center: false);
  index.cell(4, 0, 'Sl. No.', bold: true, fill: _lightCyan);
  index.cell(4, 1, 'Items', bold: true, fill: _lightCyan);
  index.cell(4, 2, 'Availability', bold: true, fill: _lightCyan);
  for (var i = 0; i < items.length; i++) {
    index.cell(5 + i, 0, i + 1);
    index.cell(5 + i, 1, items[i].title, center: false);
    index.cell(5 + i, 2, uploaded.contains(items[i].id) ? 'Available' : '');
  }
  index.widths..[0] = 8..[1] = 60..[2] = 14;

  // ---- CO ATT INTERNAL -------------------------------------------------------------------
  final n = d.assessments.length, cos = d.coCodes, k = cos.length;
  final students = d.internal.length;
  final lastCol = 1 + n + k;
  final internal = _Grid();
  _heading(internal, info, subject, 'COURSE OUTCOME EVALUATION FOR INTERNAL ASSESSMENTS', lastCol);
  const top = 5;
  internal.cell(top, 0, '', fill: _lightCyan);
  internal.cell(top, 1, '', fill: _lightCyan);
  for (var i = 0; i < n; i++) {
    internal.cell(top, 2 + i, d.assessments[i].name, bold: true, fill: _lightCyan);
  }
  if (k > 0) internal.box(top, 2 + n, top, 1 + n + k, 'ATTAINMENTS %', bold: true, fill: _magenta);
  internal.box(top + 1, 0, top + 1, 1, 'Maximum Marks', bold: true, fill: _purple);
  internal.box(top + 2, 0, top + 2, 1, 'Course Outcomes', bold: true, fill: _purple);
  for (var i = 0; i < n; i++) {
    internal.cell(top + 1, 2 + i, d.assessments[i].max, fill: _purple);
    internal.cell(top + 2, 2 + i, d.assessments[i].co, fill: _purple);
  }
  for (var j = 0; j < k; j++) {
    internal.cell(top + 1, 2 + n + j, '', fill: _purple);
    internal.cell(top + 2, 2 + n + j, cos[j], bold: true, fill: _purple);
  }
  final head = top + 3;
  internal.cell(head, 0, 'No', bold: true);
  internal.cell(head, 1, 'Name', bold: true);
  for (var i = 0; i < n; i++) {
    internal.cell(head, 2 + i, '');
  }
  for (var j = 0; j < k; j++) {
    internal.cell(head, 2 + n + j, '${cos[j]} %', bold: true);
  }
  final maxRow = top + 2; // 1-based row of "Maximum Marks"
  final first = head + 2; // 1-based first student row
  final last = first + students - 1;
  String col(int i) => columnName(i);
  for (var s = 0; s < students; s++) {
    final row = d.internal[s];
    final r = head + 1 + s;
    internal.cell(r, 0, num.tryParse(row.roll) ?? row.roll);
    internal.cell(r, 1, row.name, center: false);
    for (var i = 0; i < n; i++) {
      internal.cell(r, 2 + i, i < row.marks.length ? row.marks[i] : null);
    }
    for (var j = 0; j < k; j++) {
      final mine = [for (var i = 0; i < n; i++) if (d.assessments[i].co == cos[j]) i];
      internal.cell(
          r,
          2 + n + j,
          Formula(
              'ROUND((${[for (final i in mine) '${col(2 + i)}${r + 1}'].join('+')})/'
              '(${[for (final i in mine) '${col(2 + i)}\$$maxRow'].join('+')})*100,0)',
              d.studentCoPct(row, cos[j])),
          fmt: 1);
    }
  }
  String? xRef;
  if (students > 0 && k > 0) {
    final pct = head + 1 + students, lvl = pct + 1, avgPct = pct + 2, avgLvl = pct + 3;
    final a = col(2 + n), z = col(1 + n + k);
    for (final (r, label, fill) in [
      (pct, 'CO Attainment %', _magenta),
      (lvl, 'Attainment levels', _yellow),
      (avgPct, 'Average CO attainment %', _purple),
      (avgLvl, 'Average attainment level (X)', _cyan),
    ]) {
      internal.box(r, 0, r, 1 + n, label, bold: true, fill: fill);
    }
    for (var j = 0; j < k; j++) {
      final c = col(2 + n + j);
      final p = d.coPassPct(cos[j]);
      internal.cell(pct, 2 + n + j, Formula('COUNTIF($c$first:$c$last,">="&$_tPass)/$students*100', p),
          bold: true, fill: _magenta, fmt: 2);
      internal.cell(lvl, 2 + n + j, Formula(_levelFormula('$c${pct + 1}', _tInternal), p == null ? null : d.internalLevel(p)),
          bold: true, fill: _yellow);
    }
    internal.box(avgPct, 2 + n, avgPct, 1 + n + k, Formula('AVERAGE($a${pct + 1}:$z${pct + 1})', d.averageCoPct),
        bold: true, fill: _purple, fmt: 2);
    internal.box(avgLvl, 2 + n, avgLvl, 1 + n + k, Formula('AVERAGE($a${lvl + 1}:$z${lvl + 1})', d.internalAttainment),
        bold: true, fill: _cyan, fmt: 2);
    xRef = "'CO ATT INTERNAL'!$a${avgLvl + 1}";
  }
  internal.widths
    ..[0] = 7
    ..[1] = 32;
  for (var c = 2; c <= lastCol; c++) {
    internal.widths[c] = 13;
  }

  // ---- CO ATT BOARD ----------------------------------------------------------------------
  final board = _Grid();
  _heading(board, info, subject, 'COURSE OUTCOME EVALUATION FOR BOARD EXAMINATION', 7);
  const bh = 5;
  for (final (c, h) in [(0, 'Roll No.'), (1, 'Reg. No.'), (2, 'NAME'), (3, 'APPEARANCE'), (4, 'GRADE')]) {
    board.cell(bh, c, h, bold: true, fill: _lightCyan);
  }
  final bFirst = bh + 2, bLast = bFirst + d.board.length - 1;
  for (var i = 0; i < d.board.length; i++) {
    final r = d.board[i];
    board.cell(bh + 1 + i, 0, num.tryParse(r.roll) ?? r.roll);
    board.cell(bh + 1 + i, 1, r.reg);
    board.cell(bh + 1 + i, 2, r.name, center: false);
    board.cell(bh + 1 + i, 3, r.appearance);
    board.cell(bh + 1 + i, 4, r.grade);
  }
  String? yRef;
  if (d.appeared.isNotEmpty) {
    board.box(bh, 6, bh, 7, 'CO ATTAINMENT - BOARD EXAMINATION', bold: true, fill: _cyan);
    board.cell(bh + 1, 6, 'No. of students appeared', center: false);
    board.cell(bh + 1, 7, Formula('COUNTIF(D$bFirst:D$bLast,"P")', d.appeared.length));
    board.cell(bh + 2, 6, 'Students with D grade and above', center: false);
    board.cell(
        bh + 2,
        7,
        Formula('SUMPRODUCT((D$bFirst:D$bLast="P")*((E$bFirst:E$bLast="S")+(E$bFirst:E$bLast="A")+(E$bFirst:E$bLast="B")'
            '+(E$bFirst:E$bLast="C")+(E$bFirst:E$bLast="D")))', d.passedD));
    board.cell(bh + 3, 6, 'Percentage', center: false);
    board.cell(bh + 3, 7, Formula('H${bh + 3}/H${bh + 2}*100', d.boardPct), fmt: 2);
    board.cell(bh + 4, 6, 'Attainment level (Y)', bold: true, fill: _cyan, center: false);
    board.cell(bh + 4, 7, Formula(_levelFormula('H${bh + 4}', _tBoard), d.boardAttainment), bold: true, fill: _cyan);
    yRef = "'CO ATT BOARD'!H${bh + 5}";
    board.cell(bh + 6, 6, 'Grade', bold: true, fill: _lightCyan);
    board.cell(bh + 6, 7, 'Students', bold: true, fill: _lightCyan);
    for (var i = 0; i < grades.length; i++) {
      board.cell(bh + 7 + i, 6, grades[i]);
      board.cell(bh + 7 + i, 7, Formula('COUNTIF(E$bFirst:E$bLast,"${grades[i]}")', d.gradeCount(grades[i])));
    }
    final s = bh + 8 + grades.length;
    board.box(s, 6, s, 7, 'CO attainment for the course', bold: true, fill: _magenta);
    board.cell(s + 1, 6, 'Internal level (X)', center: false);
    board.cell(s + 1, 7, xRef == null ? '-' : Formula('TARGET!D18', d.internalAttainment), fmt: 2);
    board.cell(s + 2, 6, 'Board level (Y)', center: false);
    board.cell(s + 2, 7, Formula('H${bh + 5}', d.boardAttainment));
    board.cell(s + 3, 6, '0.3 X + 0.7 Y', bold: true, fill: _yellow, center: false);
    board.cell(s + 3, 7, xRef == null ? '-' : Formula('TARGET!D20', d.overall), bold: true, fill: _yellow, fmt: 2);
  }
  board.widths
    ..[0] = 9
    ..[1] = 16
    ..[2] = 32
    ..[3] = 13
    ..[4] = 9
    ..[5] = 3
    ..[6] = 34
    ..[7] = 12;

  // ---- TARGET ----------------------------------------------------------------------------
  final t = _Grid();
  t.box(0, 0, 0, 3, 'TARGET ATTAINMENT LEVEL', bold: true, fill: _sky, size: 13);
  for (final (c, h) in [(0, 'Sl No'), (1, 'Factors'), (2, '%'), (3, 'Level')]) {
    t.cell(1, c, h, bold: true, fill: _lightCyan);
  }
  t.cell(2, 0, 1);
  t.cell(2, 1, 'Students with D grade and above in the previous year', center: false);
  t.cell(2, 2, d.previousPct);
  t.cell(2, 3, '-');
  t.cell(3, 0, 2);
  t.cell(3, 1, 'Statewise average result of the course', center: false);
  t.cell(3, 2, d.stateAverage);
  t.cell(3, 3, '-');
  t.cell(4, 0, 3);
  t.cell(4, 1, "Subject expert teacher's suggestion", center: false);
  t.cell(4, 2, d.expertPct);
  t.cell(4, 3, Formula('C5/100*3', d.targetLevel), fmt: 2);
  t.box(5, 0, 5, 2, 'Target level of the course is selected as', bold: true, fill: _orange);
  t.cell(5, 3, Formula('D5', d.targetLevel), bold: true, fill: _orange, fmt: 2);

  t.box(7, 0, 7, 3, 'Internal assessment (X)', bold: true, fill: _blue);
  void setting(int row, String label, num v) {
    t.box(row, 0, row, 1, label, center: false);
    t.cell(row, 2, v);
    t.cell(row, 3, '');
  }

  setting(8, 'A student counts for a CO at or above (% of marks)', d.passMark);
  setting(9, 'Level 1 when students counted reach (%)', d.internalCuts[0]);
  setting(10, 'Level 2 when students counted reach (%)', d.internalCuts[1]);
  setting(11, 'Level 3 when students counted reach (%)', d.internalCuts[2]);
  t.box(12, 0, 12, 3, 'Board examination (Y)', bold: true, fill: _purple);
  setting(13, 'Level 1 when students with D grade and above reach (%)', d.boardCuts[0]);
  setting(14, 'Level 2 when students with D grade and above reach (%)', d.boardCuts[1]);
  setting(15, 'Level 3 when students with D grade and above reach (%)', d.boardCuts[2]);
  t.box(16, 0, 16, 3, 'Result', bold: true, fill: _green);
  void result(int row, String label, Object? v, {String? fill}) {
    t.box(row, 0, row, 2, label, bold: fill != null, fill: fill, center: false);
    t.cell(row, 3, v, bold: fill != null, fill: fill, fmt: 2);
  }

  result(17, 'Internal level X (average of the CO levels)', xRef == null ? '-' : Formula(xRef, d.internalAttainment));
  result(18, 'Board level Y', yRef == null ? '-' : Formula(yRef, d.boardAttainment));
  final haveBoth = xRef != null && yRef != null;
  result(19, 'Overall CO attainment = 0.3 X + 0.7 Y', haveBoth ? Formula('0.3*D18+0.7*D19', d.overall) : '-', fill: _yellow);
  result(
      20,
      'Target met?',
      haveBoth ? Formula('IF(D20>=D6,"Yes","No")', d.overall! >= d.targetLevel ? 'Yes' : 'No') : '-');
  t.box(22, 0, 22, 3, 'Change a number in column C and every sheet recalculates.', border: false, center: false, wrap: false);
  t.widths
    ..[0] = 8
    ..[1] = 62
    ..[2] = 10
    ..[3] = 10;

  // ---- PO ATT ----------------------------------------------------------------------------
  final used = poKeys.where((p) => outcomes.any((o) => o.po.containsKey(p))).toList();
  final u = used.length;
  final po = _Grid();
  final att = d.attainmentForPo;
  final mapAt = u + 2; // column where the mapping table starts
  _heading(po, info, subject, 'PO ATTAINMENT', mapAt + u);
  po.box(4, 0, 4, u < 5 ? 5 : u, 'Semester ${subject.semester} / ${subject.name} (${subject.code})',
      bold: true, fill: _lavender, wrap: false);
  po.cell(5, 0, 'Course Attainment', bold: true, fill: _lime);
  po.cell(5, 1,
      d.poOverride ?? (att == null ? '-' : Formula('TARGET!D20', att)),
      bold: true, fill: _sky, fmt: 2);
  const attCell = r'$B$6';
  po.cell(7, 0, 'CO', bold: true, fill: _lavender);
  for (var c = 0; c < u; c++) {
    po.cell(7, 1 + c, used[c], bold: true, fill: _lavender);
  }
  po.box(6, mapAt, 6, mapAt + u, 'CO-PO mapping', bold: true, fill: _lavender);
  po.cell(7, mapAt, 'CO', bold: true, fill: _lavender);
  for (var c = 0; c < u; c++) {
    po.cell(7, mapAt + 1 + c, used[c], bold: true, fill: _lavender);
  }
  for (var i = 0; i < outcomes.length; i++) {
    final r = 8 + i;
    po.cell(r, 0, outcomes[i].code, bold: true);
    po.cell(r, mapAt, outcomes[i].code, bold: true);
    for (var c = 0; c < u; c++) {
      final m = outcomes[i].po[used[c]];
      po.cell(r, mapAt + 1 + c, m ?? '-');
      po.cell(r, 1 + c, m == null || att == null ? '-' : Formula('${columnName(mapAt + 1 + c)}${r + 1}*$attCell/3', d.poValue(m)),
          fmt: 2);
    }
  }
  final avgRow = 8 + outcomes.length;
  po.cell(avgRow, 0, 'Average', bold: true, fill: _yellow);
  final havePo = outcomes.isNotEmpty && u > 0 && att != null;
  for (var c = 0; c < u; c++) {
    po.cell(
        avgRow,
        1 + c,
        havePo
            ? Formula('AVERAGE(${columnName(1 + c)}9:${columnName(1 + c)}${avgRow})', d.poAverage(used[c], outcomes))
            : '-',
        bold: true,
        fill: _yellow,
        fmt: 2);
  }
  BarChart? chart;
  if (havePo) {
    final x = avgRow + 2;
    po.cell(x, 0, 'PO', bold: true, fill: _lightCyan);
    po.cell(x + 1, 0, 'Attainment', bold: true, fill: _lightCyan);
    for (var c = 0; c < u; c++) {
      po.cell(x, 1 + c, used[c], bold: true);
      po.cell(x + 1, 1 + c, Formula('${columnName(1 + c)}${avgRow + 1}', d.poAverage(used[c], outcomes)), fmt: 2);
    }
    chart = BarChart(
      title: 'PO ATTAINMENT FOR THE COURSE ${subject.code}',
      categories: used,
      values: [for (final p in used) d.poAverage(p, outcomes)],
      categoryRef: "'PO ATT'!\$B\$${x + 1}:\$${columnName(u)}\$${x + 1}",
      valueRef: "'PO ATT'!\$B\$${x + 2}:\$${columnName(u)}\$${x + 2}",
      xTitle: 'PO',
      yTitle: 'Attainment level',
      fromCol: 0,
      fromRow: x + 4,
      toCol: u < 6 ? 7 : u + 2,
      toRow: x + 22,
    );
  }
  po.widths[0] = 20;
  for (var c = 1; c <= u; c++) {
    po.widths[c] = 10;
  }
  po.widths[u + 1] = 3;
  po.widths[mapAt] = 8;
  for (var c = 1; c <= u; c++) {
    po.widths[mapAt + c] = 8;
  }

  return writeXlsx(
    {
      'Index': index.rows,
      'TARGET': t.rows,
      'CO ATT INTERNAL': internal.rows,
      'CO ATT BOARD': board.rows,
      'PO ATT': po.rows,
    },
    layouts: {
      'Index': index.layout,
      'TARGET': t.layout,
      'CO ATT INTERNAL': internal.layout,
      'CO ATT BOARD': board.layout,
      'PO ATT': po.layout,
    },
    charts: {if (chart != null) 'PO ATT': chart},
  );
}

/// A blank (or pre-filled) mark sheet in the layout of CO ATT INTERNAL. It reads back with parseMarks.
Uint8List marksTemplate(ReportInfo info, Subject subject, AttainmentData d) {
  final g = _Grid();
  final n = d.assessments.length;
  _heading(g, info, subject, 'COURSE OUTCOME EVALUATION FOR INTERNAL ASSESSMENTS', 1 + n);
  g.cell(5, 0, '', fill: _lightCyan);
  g.cell(5, 1, '', fill: _lightCyan);
  g.box(6, 0, 6, 1, 'Maximum Marks', bold: true, fill: _purple);
  g.box(7, 0, 7, 1, 'Course Outcomes', bold: true, fill: _purple);
  for (var i = 0; i < n; i++) {
    g.cell(5, 2 + i, d.assessments[i].name, bold: true, fill: _lightCyan);
    g.cell(6, 2 + i, d.assessments[i].max, fill: _purple);
    g.cell(7, 2 + i, d.assessments[i].co, fill: _purple);
    g.cell(8, 2 + i, '');
  }
  g.cell(8, 0, 'No', bold: true);
  g.cell(8, 1, 'Name', bold: true);
  final rows = d.internal.isEmpty ? 60 : d.internal.length;
  for (var s = 0; s < rows; s++) {
    final row = s < d.internal.length ? d.internal[s] : null;
    g.cell(9 + s, 0, row == null ? s + 1 : num.tryParse(row.roll) ?? row.roll);
    g.cell(9 + s, 1, row?.name ?? '', center: false);
    for (var i = 0; i < n; i++) {
      g.cell(9 + s, 2 + i, row != null && i < row.marks.length ? row.marks[i] : null);
    }
  }
  g.widths
    ..[0] = 7
    ..[1] = 32;
  for (var i = 0; i < n; i++) {
    g.widths[2 + i] = 13;
  }
  g.box(rows + 10, 0, rows + 10, 1 + n,
      'Fill the name and marks, keep the Maximum Marks and Course Outcomes rows, then upload this file in the app.',
      border: false, center: false);
  return writeXlsx({'CO ATT INTERNAL': g.rows}, layouts: {'CO ATT INTERNAL': g.layout});
}

/// A blank (or pre-filled) board result sheet. It reads back with parseBoard.
Uint8List boardTemplate(ReportInfo info, Subject subject, AttainmentData d) {
  final g = _Grid();
  _heading(g, info, subject, 'COURSE OUTCOME EVALUATION FOR BOARD EXAMINATION', 4);
  for (final (c, h) in [(0, 'Roll No.'), (1, 'Reg. No.'), (2, 'NAME'), (3, 'APPEARANCE'), (4, 'GRADE')]) {
    g.cell(5, c, h, bold: true, fill: _lightCyan);
  }
  final rows = d.board.isEmpty ? 60 : d.board.length;
  for (var s = 0; s < rows; s++) {
    final r = s < d.board.length ? d.board[s] : null;
    g.cell(6 + s, 0, r == null ? s + 1 : num.tryParse(r.roll) ?? r.roll);
    g.cell(6 + s, 1, r?.reg ?? '');
    g.cell(6 + s, 2, r?.name ?? '', center: false);
    g.cell(6 + s, 3, r?.appearance ?? 'P');
    g.cell(6 + s, 4, r?.grade ?? '');
  }
  g.box(rows + 7, 0, rows + 7, 4, 'APPEARANCE: P = appeared, A = absent.  GRADE: S, A, B, C, D, E or F.',
      border: false, center: false);
  g.widths
    ..[0] = 9
    ..[1] = 16
    ..[2] = 32
    ..[3] = 13
    ..[4] = 9;
  return writeXlsx({'CO ATT BOARD': g.rows}, layouts: {'CO ATT BOARD': g.layout});
}
