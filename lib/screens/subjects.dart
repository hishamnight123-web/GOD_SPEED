import 'package:flutter/cupertino.dart';

import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'attainment_view.dart';
import 'course_file.dart';
import 'home.dart';
import 'outcomes.dart';
import 'years.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    Future<void> teach(Subject s) => attempt(context, () => state.claim(s), 'You now teach ${s.code}');
    return LargePage(
      title: 'Subjects',
      onRefresh: () => attempt(context, state.reload),
      actions: [
        if (state.isHead && state.yearId != null) IconAction(CupertinoIcons.add, 'Add subject', () => editSubject(context, null)),
      ],
      children: [
        if (state.deptId == null)
          const Empty(CupertinoIcons.building_2_fill, 'No department selected', 'Open Faculty to add or choose a department.')
        else if (state.yearId == null)
          Empty(CupertinoIcons.calendar, 'No academic year yet',
              state.isHead ? 'Create the first academic year to start adding subjects.' : 'Your HOD has not created an academic year yet.',
              action: state.isHead ? Button('Create academic year', onTap: () => createYearSheet(context)) : null)
        else ...[
          Text('Academic year ${state.yearName} · ${state.departmentName}', style: t(context, Type.subhead, color: P.secondary)),
          if (state.catalogue.isEmpty)
            Empty(CupertinoIcons.book, 'No subjects yet',
                state.isHead ? 'Add the department\'s subjects. Teachers then choose theirs.' : 'The HOD has not added subjects yet.',
                action: state.isHead ? Button('Add subject', onTap: () => editSubject(context, null)) : null),
          if (state.isHead)
            for (final s in state.subjects) _SubjectCard(s, onTeach: state.isAdmin ? null : teach)
          else ...[
            if (state.catalogue.isNotEmpty && state.subjects.isEmpty)
              const Empty(CupertinoIcons.hand_point_right, 'Choose your subjects', 'Tap Teach on a subject below to start its course file.'),
            for (final s in state.subjects) _SubjectCard(s),
            if (state.available.isNotEmpty)
              Group(
                header: 'Available subjects',
                footer: 'Subjects the HOD created that nobody teaches yet.',
                children: [
                  for (final s in state.available)
                    Tile(
                      title: '${s.code}  ${s.name}',
                      subtitle: s.meta,
                      trailing: Button('Teach', kind: Kind.tinted, onTap: () => teach(s)),
                    ),
                ],
              ),
          ],
        ],
      ],
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard(this.subject, {this.onTeach});
  final Subject subject;
  final Future<void> Function(Subject)? onTeach;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.itemsOf(subject.id);
    final done = items.where(state.hasFiles).length;
    return Pressable(
      onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => SubjectScreen(subject.id))),
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(subject.code, style: t(context, Type.footnote, color: P.accent, weight: FontWeight.w700)),
                Text(subject.name, style: t(context, Type.headline)),
                const SizedBox(height: 4),
                Text(subject.meta, style: t(context, Type.footnote, color: P.secondary)),
                Text(state.teacherName(subject.teacherId), style: t(context, Type.footnote, color: P.secondary)),
              ]),
            ),
            const SizedBox(width: 12),
            Ring(size: 58, value: items.isEmpty ? 0 : done / items.length, center: '$done/${items.length}',
                label: '$done of ${items.length} course file items have documents'),
          ]),
          if (onTeach != null && subject.teacherId == null) ...[
            const SizedBox(height: 12),
            Button('I teach this subject', kind: Kind.tinted, expand: true, onTap: () => onTeach!(subject)),
          ],
        ]),
      ),
    );
  }
}

Future<void> editSubject(BuildContext context, Subject? existing) {
  final state = AppScope.of(context);
  final code = TextEditingController(text: existing?.code);
  final name = TextEditingController(text: existing?.name);
  var semester = existing?.semester ?? 1;
  var credits = existing?.credits ?? 4;
  var type = existing?.isLab == true ? 'lab' : 'theory';
  var teacher = existing?.teacherId ?? '';
  var dept = state.deptId ?? '';
  String deptName(String id) {
    final m = state.departments.where((d) => d['id'] == id);
    return m.isEmpty ? '' : '${m.first['name']}';
  }

  return showSheet<void>(
    context,
    existing == null ? 'Add subject' : 'Edit subject',
    (sheet) => StatefulBuilder(
      builder: (context, set) => Column(children: [
        // Admin picks any department (or adds one); an HOD's subjects always belong to their own.
        if (existing == null && state.isAdmin)
          Choice<String>('Department', value: dept, options: [for (final d in state.departments) '${d['id']}', '__new'],
              name: (v) => v == '__new' ? '+ Add a new department…' : deptName(v), onChanged: (v) async {
            if (v != '__new') return set(() => dept = v);
            final n = await askText(context, 'Add department', 'Department name');
            if (n == null || n.trim().isEmpty || !context.mounted) return;
            final before = state.departments.map((d) => d['id']).toSet();
            final ok = await attempt(context, () => state.addDepartment(n.trim()), 'Department added');
            if (ok && context.mounted) {
              set(() => dept = '${state.departments.firstWhere((d) => !before.contains(d['id']))['id']}');
            }
          })
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text('Department: ${state.departmentName}', style: t(context, Type.subhead, color: P.secondary)),
          ),
        Field('Subject code', code, hint: 'CH401'),
        Field('Subject name', name, hint: 'Embedded Systems'),
        Choice<int>('Semester', value: semester, options: const [1, 2, 3, 4, 5, 6, 7, 8], name: (v) => '$v',
            onChanged: (v) => set(() => semester = v)),
        Choice<int>('Credits', value: credits, options: const [1, 2, 3, 4, 5, 6], name: (v) => '$v',
            onChanged: (v) => set(() => credits = v)),
        if (existing == null)
          Choice<String>('Type', value: type, options: const ['theory', 'lab'],
              name: (v) => v == 'lab' ? 'Practical (lab index)' : 'Theory (22 items)', onChanged: (v) => set(() => type = v)),
        if (dept == state.deptId)
          Choice<String>('Teacher', value: teacher, options: ['', for (final f in state.faculty) f.id],
              name: (v) => v.isEmpty ? 'Unassigned' : state.teacherName(v), onChanged: (v) => set(() => teacher = v)),
        Button('Save', expand: true, onTap: () async {
          if (code.text.trim().isEmpty || name.text.trim().isEmpty) {
            toast(context, 'Enter a code and a name.', error: true);
            return;
          }
          final ok = await attempt(context, () async {
            if (existing == null && dept.isNotEmpty && dept != state.deptId) await state.selectDepartment(dept);
            await state.saveSubject(existing, {
              'code': code.text.trim(), 'name': name.text.trim(), 'semester': semester, 'credits': credits,
              'type': type, 'teacher_id': teacher.isEmpty || dept != state.deptId ? null : teacher,
            });
          }, 'Subject saved in ${state.departmentName}');
          if (ok && sheet.mounted) Navigator.pop(sheet);
        }),
      ]),
    ),
  );
}

class SubjectScreen extends StatefulWidget {
  const SubjectScreen(this.subjectId, {super.key});
  final String subjectId;
  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final subject = state.subject(widget.subjectId);
    if (subject == null) {
      return const CupertinoPageScaffold(
          navigationBar: CupertinoNavigationBar(), child: Center(child: Text('This subject was removed.')));
    }
    return LargePage(
      title: subject.code,
      onRefresh: () => attempt(context, state.reload),
      actions: [
        IconAction(CupertinoIcons.arrow_down_doc, 'Export course dossier PDF', () => exportDossier(context, subject.id)),
        if (state.isHead) ...[
          IconAction(CupertinoIcons.pencil, 'Edit subject', () => editSubject(context, subject)),
          IconAction(CupertinoIcons.trash, 'Delete subject', () async {
            if (!await confirm(context, 'Delete ${subject.code}?',
                'Its course file, uploads (including shared items 1–3 uploaded here), outcomes and marks are deleted.', 'Delete')) {
              return;
            }
            if (!context.mounted) return;
            final navigator = Navigator.of(context);
            if (await attempt(context, () => state.deleteSubject(subject))) navigator.pop();
          }),
        ],
      ],
      children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(subject.name, style: t(context, Type.title)),
          Text('${subject.meta} · ${state.teacherName(subject.teacherId)}', style: t(context, Type.subhead, color: P.secondary)),
          Text(state.departmentName, style: t(context, Type.footnote, color: P.accent, weight: FontWeight.w600)),
        ]),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<int>(
            groupValue: _tab,
            onValueChanged: (v) => setState(() => _tab = v!),
            children: const {
              0: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Course file')),
              1: Text('Outcomes'),
              2: Text('Attainment'),
            },
          ),
        ),
        switch (_tab) {
          0 => CourseFileView(subject.id),
          1 => OutcomesList(subject.id),
          _ => AttainmentView(subject.id),
        },
        if (subject.teacherId == state.user!.id)
          Button('Stop teaching this subject', kind: Kind.plain, expand: true, onTap: () async {
            if (!await confirm(context, 'Stop teaching ${subject.code}?',
                'It becomes available to other teachers. Documents you uploaded stay in its course file.', 'Stop teaching')) {
              return;
            }
            if (!context.mounted) return;
            final navigator = Navigator.of(context);
            if (await attempt(context, () => state.release(subject), 'Released ${subject.code}')) navigator.pop();
          }),
      ],
    );
  }
}
