import 'package:flutter/cupertino.dart';

import '../attainment.dart';
import '../io/excel_export.dart';
import '../io/importers.dart';
import '../io/sheets.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';

String _f(num? v) => v == null ? '–' : v.toStringAsFixed(2);
String _f2(num? v) => v == null ? '–' : v.toStringAsFixed(2);

// Colours of the department workbook.
const _cyan = Color(0xFF00E5FF);
const _lightCyan = Color(0xFFCCF2FF);
const _purple = Color(0xFFD9C3F0);
const _magenta = Color(0xFFFF66FF);
const _yellow = Color(0xFFFFFF00);
const _orange = Color(0xFFFFC000);
const _lavender = Color(0xFFE4DFEC);
const _line = Color(0xFF8E8E93);

class _PoChart extends StatelessWidget {
  const _PoChart(this.labels, this.values);
  final List<String> labels;
  final List<double?> values;

  @override
  Widget build(BuildContext context) {
    const h = 150.0;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      SizedBox(
        height: h + 28,
        width: 22,
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final v in ['3', '2', '1', '0']) Text(v, style: t(context, Type.footnote, color: P.secondary)),
        ]),
      ),
      for (var i = 0; i < labels.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(values[i] == null ? '' : values[i]!.toStringAsFixed(2), style: t(context, Type.footnote)),
              const SizedBox(height: 3),
              Container(height: (values[i] ?? 0) / 3 * h, decoration: BoxDecoration(color: const Color(0xFF70AD47), borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 6),
              Text(labels[i], style: t(context, Type.footnote)),
            ]),
          ),
        ),
    ]);
  }
}

class AttainmentView extends StatelessWidget {
  const AttainmentView(this.subjectId, {super.key});
  final String subjectId;

  /// Edits a copy, so a failed save leaves the screen unchanged.
  Future<bool> _change(BuildContext context, void Function(AttainmentData) edit, [String? done]) {
    final state = AppScope.of(context);
    return attempt(context, () async {
      final copy = AttainmentData.fromJson(state.attainmentOf(subjectId).toJson());
      edit(copy);
      await state.saveAttainment(subjectId, copy);
    }, done);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final d = state.attainmentOf(subjectId);
    final outcomes = state.outcomesOf(subjectId);
    final subject = state.subject(subjectId)!;
    final edit = state.canEditAttainment(subjectId);
    final info = reportInfo(state, subject.teacherId);
    final overall = d.overall;
    final met = overall != null && overall >= d.targetLevel;
    final used = poKeys.where((p) => outcomes.any((o) => o.po.containsKey(p))).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Panel(
        child: Row(children: [
          Ring(
              size: 108,
              value: (overall ?? 0) / 3,
              color: overall == null ? P.accent : met ? P.good : P.warn,
              center: _f(overall),
              label: 'Overall CO attainment ${_f(overall)} out of 3'),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Overall CO attainment', style: t(context, Type.headline)),
              Text('0.3 × internal + 0.7 × board', style: t(context, Type.footnote, color: P.secondary)),
              const SizedBox(height: 8),
              Text('Internal (X): ${_f(d.internalAttainment)}', style: t(context, Type.subhead)),
              Text('Board (Y): ${_f(d.boardAttainment)}', style: t(context, Type.subhead)),
              Text('Target: ${_f(d.targetLevel)}', style: t(context, Type.subhead)),
              if (overall != null) ...[
                const SizedBox(height: 6),
                Badge(met ? 'Target met' : 'Below target', met ? P.good : P.warn),
              ],
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Button('Export Excel', icon: CupertinoIcons.table, onTap: () => attempt(context, () async {
              final bytes = attainmentWorkbook(info, subject, state.itemsOf(subjectId), {for (final i in state.itemsOf(subjectId)) if (state.hasFiles(i)) i.id}, outcomes, d);
              await saveFile(context, '${subject.code} CO-PO attainment.xlsx', bytes);
            })),
        Button('Export PDF', kind: Kind.tinted, icon: CupertinoIcons.arrow_down_doc, onTap: () => exportDossier(context, subjectId)),
        if (edit) Button('Target & settings', kind: Kind.tinted, icon: CupertinoIcons.slider_horizontal_3, onTap: () => _settings(context, d)),
      ]),
      if (!edit)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text("View only. Marks, results and targets are edited by the subject's teacher.",
              style: t(context, Type.footnote, color: P.secondary)),
        ),
      const SizedBox(height: 24),

      // ---- Target ----
      Group(
        header: 'Target',
        footer: 'Target level = suggestion % ÷ 100 × 3. The other two factors are kept as reference.',
        children: [
          Tile(title: 'Previous year: D grade and above', trailing: Text(d.previousPct == null ? '–' : '${d.previousPct}%', style: t(context, Type.body, color: P.secondary))),
          Tile(title: 'Statewise average result', trailing: Text(d.stateAverage == null ? '–' : '${d.stateAverage}%', style: t(context, Type.body, color: P.secondary))),
          Tile(
              title: "Subject expert teacher's suggestion",
              trailing: Text('${d.expertPct}%  →  ${_f(d.targetLevel)}', style: t(context, Type.body, weight: FontWeight.w600)),
              onTap: edit ? () => _settings(context, d) : null),
          Tile(title: 'Target level of the course is selected as', trailing: Badge(_f(d.targetLevel), _orange)),
        ],
      ),
      const SizedBox(height: 24),

      // ---- Internal ----
      const Heading('CO attainment: internal assessment'),
      if (d.internal.isEmpty)
        const Empty(CupertinoIcons.doc_text, 'No marks yet', 'Download the mark sheet, fill it in and upload it.')
      else
        _internalTable(context, d, edit),
      if (edit) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          Button('Download mark sheet', kind: Kind.tinted, icon: CupertinoIcons.arrow_down_doc, onTap: () => attempt(context, () async {
                await saveFile(context, '${subject.code} marks template.xlsx', marksTemplate(info, subject, d));
              })),
          Button('Upload marks', kind: Kind.tinted, icon: CupertinoIcons.arrow_up_doc, onTap: () => _importMarks(context)),
          Button('Add student', kind: Kind.tinted, icon: CupertinoIcons.person_add, onTap: () => _editStudent(context, null)),
          Button('Assessments', kind: Kind.tinted, icon: CupertinoIcons.list_number, onTap: () => _assessments(context)),
        ]),
      ],
      const SizedBox(height: 24),

      // ---- Board ----
      Group(header: 'CO attainment: board examination', children: [
        if (d.board.isEmpty) const Tile(title: 'No results yet'),
        if (d.boardPct != null) ...[
          Tile(title: 'Students appeared', trailing: Text('${d.appeared.length}', style: t(context, Type.body))),
          Tile(title: 'D grade and above', trailing: Text('${d.passedD}', style: t(context, Type.body))),
          Tile(title: 'Percentage', trailing: Text('${d.boardPct!.toStringAsFixed(2)}%', style: t(context, Type.body))),
          Tile(title: 'Attainment level (Y)', trailing: Badge('Level ${d.boardAttainment}', _cyan)),
        ],
        if (d.board.isNotEmpty)
          Tile(
            title: 'Grades',
            subtitle: [for (final g in grades) '$g ${d.gradeCount(g)}'].join('   '),
            onTap: () => _board(context),
          ),
      ]),
      if (edit) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          Button('Download result sheet', kind: Kind.tinted, icon: CupertinoIcons.arrow_down_doc, onTap: () => attempt(context, () async {
                await saveFile(context, '${subject.code} board results template.xlsx', boardTemplate(info, subject, d));
              })),
          Button('Upload results', kind: Kind.tinted, icon: CupertinoIcons.arrow_up_doc, onTap: () async {
            final file = await pickFile(extensions: ['xlsx', 'csv']);
            if (file == null || !context.mounted) return;
            List<BoardRow>? rows;
            final ok = await attempt(context, () async {
              rows = parseBoard(readSpreadsheet(file.$1, file.$2));
              if (rows == null) throw const FormatException('Needs "Name" and "Grade" columns.');
            });
            if (!ok || !context.mounted) return;
            if (d.board.isNotEmpty &&
                !await confirm(context, 'Replace board results?', '${rows!.length} students will replace ${d.board.length}.', 'Replace')) {
              return;
            }
            if (!context.mounted) return;
            await _change(context, (x) => x.board..clear()..addAll(rows!), '${rows!.length} results imported');
          }),
          Button('Add result', kind: Kind.tinted, icon: CupertinoIcons.person_add, onTap: () => _editResult(context, null)),
        ]),
      ],
      const SizedBox(height: 24),

      // ---- PO ----
      const Heading('PO / PSO attainment'),
      if (used.isEmpty)
        const Empty(CupertinoIcons.graph_square, 'No mapping yet', 'Map course outcomes to POs in the Outcomes tab.')
      else ...[
        Panel(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(color: _line),
              children: [
                TableRow(children: [for (final h in ['CO', ...used]) _sheetCell(h, fill: _lavender, bold: true)]),
                for (final o in outcomes)
                  TableRow(children: [_sheetCell(o.code, bold: true), for (final p in used) _sheetCell(_f2(d.poValue(o.po[p])))]),
                TableRow(children: [
                  _sheetCell('Average', fill: _yellow, bold: true),
                  for (final p in used) _sheetCell(_f2(d.poAverage(p, outcomes)), fill: _yellow, bold: true),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(children: [
            Text('PO attainment for the course ${subject.code}', style: t(context, Type.headline)),
            const SizedBox(height: 12),
            _PoChart([for (final p in used) p], [for (final p in used) d.poAverage(p, outcomes)]),
          ]),
        ),
      ],
    ]);
  }

  /// The CO ATT INTERNAL sheet: marks per student, CO % per student and the summary rows.
  Widget _internalTable(BuildContext context, AttainmentData d, bool edit) {
    final cos = d.coCodes;
    final n = d.assessments.length;
    TableRow row(List<Widget> cells) => TableRow(children: cells);
    Widget blank({Color? fill}) => _sheetCell('', fill: fill);
    final pct = [for (final co in cos) d.coPassPct(co)];
    return Panel(
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const FixedColumnWidth(74),
          columnWidths: const {0: FixedColumnWidth(44), 1: FixedColumnWidth(170)},
          border: TableBorder.all(color: _line),
          children: [
            row([
              blank(fill: _lightCyan),
              blank(fill: _lightCyan),
              for (final a in d.assessments) _sheetCell(a.name, fill: _lightCyan, bold: true),
              for (var i = 0; i < cos.length; i++) _sheetCell(i == 0 ? 'ATTAINMENTS %' : '', fill: _magenta, bold: true),
            ]),
            row([
              _sheetCell('Maximum Marks', fill: _purple, bold: true),
              blank(fill: _purple),
              for (final a in d.assessments) _sheetCell('${a.max}', fill: _purple),
              for (final _ in cos) blank(fill: _purple),
            ]),
            row([
              _sheetCell('Course Outcomes', fill: _purple, bold: true),
              blank(fill: _purple),
              for (final a in d.assessments) _sheetCell(a.co, fill: _purple),
              for (final co in cos) _sheetCell(co, fill: _purple, bold: true),
            ]),
            row([
              _sheetCell('No', bold: true),
              _sheetCell('Name', bold: true),
              for (var i = 0; i < n; i++) blank(),
              for (final co in cos) _sheetCell('$co %', bold: true),
            ]),
            for (var s = 0; s < d.internal.length; s++)
              row([
                _sheetCell(d.internal[s].roll),
                _sheetCell(d.internal[s].name, left: true, onTap: edit ? () => _editStudent(context, s) : null),
                for (var i = 0; i < n; i++)
                  _sheetCell(i < d.internal[s].marks.length ? '${d.internal[s].marks[i] ?? ''}' : '', onTap: edit ? () => _editStudent(context, s) : null),
                for (final co in cos) _sheetCell('${d.studentCoPct(d.internal[s], co) ?? ''}'),
              ]),
            row([
              _sheetCell('CO Attainment %', fill: _magenta, bold: true),
              blank(fill: _magenta),
              for (var i = 0; i < n; i++) blank(fill: _magenta),
              for (final p in pct) _sheetCell(_f2(p), fill: _magenta, bold: true),
            ]),
            row([
              _sheetCell('Attainment levels', fill: _yellow, bold: true),
              blank(fill: _yellow),
              for (var i = 0; i < n; i++) blank(fill: _yellow),
              for (final p in pct) _sheetCell(p == null ? '–' : '${d.internalLevel(p)}', fill: _yellow, bold: true),
            ]),
            row([
              _sheetCell('Average CO attainment %', fill: _purple, bold: true),
              blank(fill: _purple),
              for (var i = 0; i < n; i++) blank(fill: _purple),
              for (var i = 0; i < cos.length; i++) _sheetCell(i == 0 ? _f2(d.averageCoPct) : '', fill: _purple, bold: true),
            ]),
            row([
              _sheetCell('Average attainment level (X)', fill: _cyan, bold: true),
              blank(fill: _cyan),
              for (var i = 0; i < n; i++) blank(fill: _cyan),
              for (var i = 0; i < cos.length; i++) _sheetCell(i == 0 ? _f2(d.internalAttainment) : '', fill: _cyan, bold: true),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _sheetCell(String s, {Color? fill, bool bold = false, bool left = false, VoidCallback? onTap}) {
    final cell = Container(
      color: fill,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      alignment: left ? Alignment.centerLeft : Alignment.center,
      child: Text(s,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: const Color(0xFF1C1C1E), fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
    );
    return onTap == null ? cell : GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: cell);
  }

  Future<void> _settings(BuildContext context, AttainmentData d) {
    TextEditingController of(num? v) => TextEditingController(text: v?.toString() ?? '');
    final expert = of(d.expertPct), previous = of(d.previousPct), state = of(d.stateAverage), po = of(d.poOverride);
    final pass = of(d.passMark);
    final ic = [for (final c in d.internalCuts) of(c)], bc = [for (final c in d.boardCuts) of(c)];
    const kb = TextInputType.numberWithOptions(decimal: true);
    return showSheet<void>(
      context,
      'Target & settings',
      (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Field("Subject expert teacher's suggestion (%)", expert, keyboard: kb),
        Field('Previous year: D grade and above (%)', previous, keyboard: kb),
        Field('Statewise average result (%)', state, keyboard: kb),
        Field('Course attainment for PO (blank = calculated)', po, keyboard: kb, hint: '0 to 3'),
        const SizedBox(height: 8),
        Text('Cut-offs', style: t(sheet, Type.headline)),
        Text('The sheet uses 50% and 60 / 70 / 80 for internal, 55 / 65 / 75 for the board.', style: t(sheet, Type.footnote, color: P.secondary)),
        Field('A student counts for a CO at or above (% of marks)', pass, keyboard: kb),
        for (var i = 0; i < 3; i++) Field('Internal: level ${i + 1} when students counted reach (%)', ic[i], keyboard: kb),
        for (var i = 0; i < 3; i++) Field('Board: level ${i + 1} when D and above reach (%)', bc[i], keyboard: kb),
        Button('Save', expand: true, onTap: () async {
          final e = asNum(expert.text), o = asNum(po.text), pm = asNum(pass.text);
          final icv = [for (final c in ic) asNum(c.text)], bcv = [for (final c in bc) asNum(c.text)];
          bool ok3(List<num?> v) => !v.contains(null) && v[0]! >= 0 && v[0]! <= v[1]! && v[1]! <= v[2]! && v[2]! <= 100;
          if (e == null || e < 0 || e > 100 || (po.text.trim().isNotEmpty && (o == null || o < 0 || o > 3))) {
            toast(sheet, 'Use 0–100 for the suggestion and 0–3 for attainment.', error: true);
            return;
          }
          if (pm == null || pm < 0 || pm > 100 || !ok3(icv) || !ok3(bcv)) {
            toast(sheet, 'Cut-offs must be 0–100 and rise from level 1 to level 3.', error: true);
            return;
          }
          final done = await _change(context, (x) {
            x.expertPct = e;
            x.previousPct = asNum(previous.text);
            x.stateAverage = asNum(state.text);
            x.poOverride = o;
            x.passMark = pm;
            x.internalCuts = [for (final c in icv) c!];
            x.boardCuts = [for (final c in bcv) c!];
          }, 'Saved');
          if (done && sheet.mounted) Navigator.pop(sheet);
        }),
      ]),
    );
  }

  Future<void> _assessments(BuildContext context) => showSheet<void>(context, 'Assessments', (_) {
        return Builder(builder: (inner) {
          final d = AppScope.of(inner).attainmentOf(subjectId);
          return Column(children: [
            Group(children: [
              for (var i = 0; i < d.assessments.length; i++)
                Tile(
                  title: d.assessments[i].name,
                  subtitle: '${d.assessments[i].co} · out of ${d.assessments[i].max}',
                  onTap: () => _editAssessment(context, i),
                ),
            ]),
            const SizedBox(height: 12),
            Button('Add assessment', kind: Kind.tinted, expand: true, onTap: () => _editAssessment(context, null)),
          ]);
        });
      });

  Future<void> _editAssessment(BuildContext context, int? index) {
    final d = AppScope.of(context).attainmentOf(subjectId);
    final a = index == null ? null : d.assessments[index];
    final name = TextEditingController(text: a?.name ?? 'Assessment ${d.assessments.length + 1}');
    final max = TextEditingController(text: '${a?.max ?? 20}');
    var co = a?.co ?? 'CO1';
    return showSheet<void>(
      context,
      index == null ? 'Add assessment' : 'Edit assessment',
      (sheet) => StatefulBuilder(
        builder: (inner, set) => Column(children: [
          Field('Name', name),
          Choice<String>('Course outcome', value: co, options: {for (var n = 1; n <= 8; n++) 'CO$n', co}.toList(),
              name: (v) => v, onChanged: (v) => set(() => co = v)),
          Field('Maximum marks', max, keyboard: TextInputType.number),
          Button('Save', expand: true, onTap: () async {
            final m = asNum(max.text);
            final highest = index == null
                ? 0
                : d.internal.fold<num>(0, (h, r) => index < r.marks.length && (r.marks[index] ?? 0) > h ? r.marks[index]! : h);
            if (name.text.trim().isEmpty || m == null || m <= 0 || m < highest) {
              toast(sheet, 'Enter a name and a maximum of at least ${highest == 0 ? 1 : highest}.', error: true);
              return;
            }
            final next = Assessment(name.text.trim(), co, m);
            final ok = await _change(
                context, (x) => index == null ? x.assessments.add(next) : x.assessments[index] = next, 'Saved');
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
          if (index != null && d.assessments.length > 1) ...[
            const SizedBox(height: 10),
            Button('Remove assessment', kind: Kind.destructive, expand: true, onTap: () async {
              if (!await confirm(sheet, 'Remove ${a!.name}?', 'Every student\'s mark for it is deleted.', 'Remove') ||
                  !context.mounted) {
                return;
              }
              final ok = await _change(context, (x) {
                x.assessments.removeAt(index);
                for (final r in x.internal) {
                  if (index < r.marks.length) r.marks.removeAt(index);
                }
              });
              if (ok && sheet.mounted) Navigator.pop(sheet);
            }),
          ],
        ]),
      ),
    );
  }

  Future<void> _importMarks(BuildContext context) async {
    final file = await pickFile(extensions: ['xlsx', 'csv']);
    if (file == null || !context.mounted) return;
    MarksImport? found;
    final ok = await attempt(context, () async {
      found = parseMarks(readSpreadsheet(file.$1, file.$2));
      if (found == null) throw const FormatException('Needs a "Name" column and at least one column of marks.');
    });
    if (!ok || !context.mounted) return;
    final import = found!;
    final max = [for (final col in import.columns) TextEditingController(text: '${col.max}')];
    await showSheet<void>(
      context,
      'Check the columns',
      (sheet) => StatefulBuilder(
        builder: (inner, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${import.students} students found in "${import.sheetName}". This replaces the current internal marks.',
              style: t(inner, Type.subhead, color: P.secondary)),
          const SizedBox(height: 14),
          for (var i = 0; i < import.columns.length; i++) ...[
            Row(children: [
              CupertinoSwitch(
                  value: import.columns[i].include, onChanged: (v) => set(() => import.columns[i].include = v)),
              const SizedBox(width: 10),
              Expanded(child: Text(import.columns[i].title, style: t(inner, Type.headline))),
            ]),
            if (import.columns[i].include) ...[
              const SizedBox(height: 8),
              Choice<String>('Course outcome',
                  value: import.columns[i].co,
                  options: [for (var n = 1; n <= 8; n++) 'CO$n'],
                  name: (v) => v,
                  onChanged: (v) => set(() => import.columns[i].co = v)),
              Field('Maximum marks', max[i], keyboard: TextInputType.number),
            ],
          ],
          Button('Import', expand: true, onTap: () async {
            for (var i = 0; i < import.columns.length; i++) {
              final m = asNum(max[i].text);
              if (import.columns[i].include && (m == null || m <= 0)) {
                toast(sheet, 'Every maximum mark must be above 0.', error: true);
                return;
              }
              if (m != null) import.columns[i].max = m;
            }
            if (!import.columns.any((x) => x.include)) return;
            final done = await _change(context, import.applyTo, 'Marks imported');
            if (done && sheet.mounted) Navigator.pop(sheet);
          }),
        ]),
      ),
    );
  }

  Future<void> _editStudent(BuildContext context, int? index) {
    final d = AppScope.of(context).attainmentOf(subjectId);
    final row = index == null ? null : d.internal[index];
    final roll = TextEditingController(text: row?.roll ?? '${d.internal.length + 1}');
    final name = TextEditingController(text: row?.name);
    final marks = [
      for (var a = 0; a < d.assessments.length; a++)
        TextEditingController(text: row != null && a < row.marks.length ? '${row.marks[a] ?? ''}' : ''),
    ];
    return showSheet<void>(
      context,
      index == null ? 'Add student' : 'Edit marks',
      (sheet) => Column(children: [
        Field('Roll number', roll),
        Field('Name', name),
        for (var a = 0; a < d.assessments.length; a++)
          Field('${d.assessments[a].name} (${d.assessments[a].co}, out of ${d.assessments[a].max})', marks[a],
              keyboard: const TextInputType.numberWithOptions(decimal: true)),
        Button('Save', expand: true, onTap: () async {
          for (var a = 0; a < marks.length; a++) {
            final m = asNum(marks[a].text);
            if (marks[a].text.trim().isNotEmpty && (m == null || m < 0 || m > d.assessments[a].max)) {
              toast(sheet, '${d.assessments[a].name} must be 0 to ${d.assessments[a].max}.', error: true);
              return;
            }
          }
          if (name.text.trim().isEmpty) return;
          final next = InternalRow(roll.text.trim(), name.text.trim(), [for (final m in marks) asNum(m.text)]);
          final ok = await _change(context, (x) => index == null ? x.internal.add(next) : x.internal[index] = next, 'Saved');
          if (ok && sheet.mounted) Navigator.pop(sheet);
        }),
        if (index != null) ...[
          const SizedBox(height: 10),
          Button('Remove student', kind: Kind.destructive, expand: true, onTap: () async {
            if (!await confirm(sheet, 'Remove ${row!.name}?', 'Their marks are deleted.', 'Remove') || !context.mounted) return;
            final ok = await _change(context, (x) => x.internal.removeAt(index));
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
        ],
      ]),
    );
  }

  Future<void> _board(BuildContext context) => showSheet<void>(context, 'Board results', (_) {
        return Builder(builder: (inner) {
          final d = AppScope.of(inner).attainmentOf(subjectId);
          return Group(children: [
            for (var i = 0; i < d.board.length; i++)
              Tile(
                title: '${d.board[i].roll}. ${d.board[i].name}',
                subtitle: d.board[i].reg,
                trailing: Badge(d.board[i].appearance == 'P' ? d.board[i].grade : 'Absent', P.accent),
                onTap: () => _editResult(context, i),
              ),
          ]);
        });
      });

  Future<void> _editResult(BuildContext context, int? index) {
    final d = AppScope.of(context).attainmentOf(subjectId);
    final row = index == null ? null : d.board[index];
    final roll = TextEditingController(text: row?.roll ?? '${d.board.length + 1}');
    final reg = TextEditingController(text: row?.reg);
    final name = TextEditingController(text: row?.name);
    var grade = row == null ? 'A' : row.appearance == 'P' && grades.contains(row.grade) ? row.grade : 'Absent';
    return showSheet<void>(
      context,
      index == null ? 'Add result' : 'Edit result',
      (sheet) => StatefulBuilder(
        builder: (inner, set) => Column(children: [
          Field('Roll number', roll),
          Field('Register number', reg),
          Field('Name', name),
          Choice<String>('Grade', value: grade, options: const [...grades, 'Absent'], name: (v) => v,
              onChanged: (v) => set(() => grade = v)),
          Button('Save', expand: true, onTap: () async {
            if (name.text.trim().isEmpty) return;
            final absent = grade == 'Absent';
            final next = BoardRow(roll.text.trim(), reg.text.trim(), name.text.trim(), absent ? 'A' : 'P', absent ? '' : grade);
            final ok = await _change(context, (x) => index == null ? x.board.add(next) : x.board[index] = next, 'Saved');
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
          if (index != null) ...[
            const SizedBox(height: 10),
            Button('Remove result', kind: Kind.destructive, expand: true, onTap: () async {
              if (!await confirm(sheet, 'Remove ${row!.name}?', 'This result is deleted.', 'Remove') || !context.mounted) return;
              final ok = await _change(context, (x) => x.board.removeAt(index));
              if (ok && sheet.mounted) Navigator.pop(sheet);
            }),
          ],
        ]),
      ),
    );
  }
}
