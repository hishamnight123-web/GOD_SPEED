/// CO/PO attainment, following the department's CO-PO ATTAINMENT workbook.
library;

import 'models.dart';

class Assessment {
  Assessment(this.name, this.co, this.max);
  String name;
  String co;
  num max;
  Json toJson() => {'name': name, 'co': co, 'max': max};
}

class InternalRow {
  InternalRow(this.roll, this.name, this.marks);
  String roll;
  String name;
  List<num?> marks;
  Json toJson() => {'roll': roll, 'name': name, 'marks': marks};
}

class BoardRow {
  BoardRow(this.roll, this.reg, this.name, this.appearance, this.grade);
  String roll, reg, name, appearance, grade;
  Json toJson() => {'roll': roll, 'reg': reg, 'name': name, 'appearance': appearance, 'grade': grade};
}

const grades = ['S', 'A', 'B', 'C', 'D', 'E', 'F'];
const gradesDAndAbove = {'S', 'A', 'B', 'C', 'D'};

class AttainmentData {
  AttainmentData({
    List<Assessment>? assessments,
    List<InternalRow>? internal,
    List<BoardRow>? board,
    this.expertPct = 60,
    this.previousPct,
    this.stateAverage,
    this.poOverride,
    this.passMark = 50,
    List<num>? internalCuts,
    List<num>? boardCuts,
  })  : internalCuts = internalCuts ?? [60, 70, 80],
        boardCuts = boardCuts ?? [55, 65, 75],
        assessments = assessments ?? defaultAssessments(),
        internal = internal ?? [],
        board = board ?? [];

  final List<Assessment> assessments;
  final List<InternalRow> internal;
  final List<BoardRow> board;
  num expertPct;
  num? previousPct;
  num? stateAverage;

  /// A student counts for a CO at this score or above (sheet: 50%).
  num passMark;

  /// Percentages of students needed for level 1, 2, 3. Defaults follow the sheet.
  List<num> internalCuts;
  List<num> boardCuts;

  /// Optional course attainment used for PO calculation instead of the computed one.
  num? poOverride;

  static List<Assessment> defaultAssessments() => [
        Assessment('Test 1', 'CO1', 20),
        Assessment('Test 2', 'CO2', 20),
        Assessment('Assignment 1', 'CO3', 20),
        Assessment('Assignment 2', 'CO4', 20),
      ];

  factory AttainmentData.fromJson(Json? j) {
    if (j == null || j.isEmpty) return AttainmentData();
    return AttainmentData(
      assessments: [
        for (final a in asList(j['assessments']))
          Assessment('${a['name']}', '${a['co']}', asNum(a['max']) ?? 20),
      ],
      internal: [
        for (final r in asList(j['internal']))
          InternalRow('${r['roll']}', '${r['name']}', [for (final m in (r['marks'] as List)) asNum(m)]),
      ],
      board: [
        for (final r in asList(j['board']))
          BoardRow('${r['roll']}', '${r['reg']}', '${r['name']}', '${r['appearance']}', '${r['grade']}'),
      ],
      expertPct: asNum(j['expert_pct']) ?? 60,
      previousPct: asNum(j['previous_pct']),
      stateAverage: asNum(j['state_average']),
      poOverride: asNum(j['po_override']),
      passMark: asNum(j['pass_mark']) ?? 50,
      internalCuts: _cuts(j['internal_cuts'], [60, 70, 80]),
      boardCuts: _cuts(j['board_cuts'], [55, 65, 75]),
    );
  }

  static List<num> _cuts(Object? v, List<num> fallback) {
    if (v is! List || v.length != 3) return fallback;
    final n = [for (final x in v) asNum(x)];
    return n.contains(null) ? fallback : [for (final x in n) x!];
  }

  Json toJson() => {
        'pass_mark': passMark,
        'internal_cuts': internalCuts,
        'board_cuts': boardCuts,
        'assessments': [for (final a in assessments) a.toJson()],
        'internal': [for (final r in internal) r.toJson()],
        'board': [for (final r in board) r.toJson()],
        'expert_pct': expertPct,
        'previous_pct': previousPct,
        'state_average': stateAverage,
        'po_override': poOverride,
      };

  /// Target level = expert suggestion % / 100 * 3 (TARGET sheet).
  double get targetLevel => expertPct / 100 * 3;

  List<String> get coCodes {
    final set = <String>{for (final a in assessments) a.co}.toList()..sort();
    return set;
  }

  /// A student's rounded percentage in one CO, or null when the CO has no maximum.
  int? studentCoPct(InternalRow row, String co) {
    num got = 0, max = 0;
    for (var i = 0; i < assessments.length; i++) {
      if (assessments[i].co != co) continue;
      max += assessments[i].max;
      got += i < row.marks.length ? (row.marks[i] ?? 0) : 0;
    }
    return max <= 0 ? null : (got / max * 100).round();
  }

  /// Share of students scoring 50% or more.
  double? coPassPct(String co) {
    if (internal.isEmpty) return null;
    final n = internal.where((r) => (studentCoPct(r, co) ?? 0) >= passMark).length;
    return n / internal.length * 100;
  }

  static int _level(double pct, List<num> c) => pct >= c[2] ? 3 : pct >= c[1] ? 2 : pct >= c[0] ? 1 : 0;
  int internalLevel(double pct) => _level(pct, internalCuts);
  int boardLevelFor(double pct) => _level(pct, boardCuts);

  /// Sheet row "Average CO attainment %": mean of the CO percentages.
  double? get averageCoPct {
    final v = [for (final co in coCodes) coPassPct(co)].whereType<double>().toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }

  /// X: average of the per-CO internal levels.
  double? get internalAttainment {
    final levels = <int>[];
    for (final co in coCodes) {
      final p = coPassPct(co);
      if (p != null) levels.add(internalLevel(p));
    }
    return levels.isEmpty ? null : levels.reduce((a, b) => a + b) / levels.length;
  }

  Iterable<BoardRow> get appeared => board.where((r) => r.appearance.toUpperCase() == 'P');
  int get passedD => appeared.where((r) => gradesDAndAbove.contains(r.grade.toUpperCase())).length;
  double? get boardPct => appeared.isEmpty ? null : passedD / appeared.length * 100;

  /// Y: board examination level.
  int? get boardAttainment => boardPct == null ? null : boardLevelFor(boardPct!);

  int gradeCount(String g) => board.where((r) => r.grade.toUpperCase() == g).length;

  /// 0.3 X + 0.7 Y
  double? get overall {
    final x = internalAttainment, y = boardAttainment;
    return (x == null || y == null) ? null : 0.3 * x + 0.7 * y;
  }

  double? get attainmentForPo => poOverride?.toDouble() ?? overall;

  /// PO attainment per CO = mapping * course attainment / 3.
  double? poValue(int? mapping) {
    final a = attainmentForPo;
    return (mapping == null || a == null) ? null : mapping * a / 3;
  }

  /// Average over the COs that actually map to this PO.
  double? poAverage(String po, List<Outcome> outcomes) {
    final v = [for (final o in outcomes) poValue(o.po[po])].whereType<double>().toList();
    return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  }
}
