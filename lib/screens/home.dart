import 'package:flutter/cupertino.dart';

import '../io/excel_export.dart';
import '../io/pdf_export.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'assistant.dart';
import 'shell.dart';

ReportInfo reportInfo(AppState s, [String? teacherId]) => ReportInfo(
    college: s.collegeName,
    department: s.departmentName,
    term: s.term,
    teacher: s.teacherName(teacherId ?? s.user!.id));

Future<void> exportDossier(BuildContext context, [String? subjectId]) {
  final state = AppScope.of(context);
  return attempt(context, () async {
    final chosen = state.subjects.where((s) => subjectId == null || s.id == subjectId);
    final bytes = await dossierPdf(reportInfo(state), [
      for (final s in chosen)
        DossierCourse(
          s,
          state.teacherName(s.teacherId),
          state.itemsOf(s.id),
          {for (final i in state.itemsOf(s.id)) i.id: [for (final f in state.filesOf(i.id)) f.name]},
          state.outcomesOf(s.id),
          state.attainmentOf(s.id),
        ),
    ]);
    final name = subjectId == null ? 'GOD-SPEED dossier.pdf' : '${chosen.first.code} dossier.pdf';
    if (context.mounted) await saveFile(context, name, bytes);
  });
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onGo});
  final ValueChanged<Section> onGo;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final done = state.itemsWithFiles;
    final progress = state.items.isEmpty ? 0.0 : done / state.items.length;
    final stats = [
      (state.isHead ? 'Subjects' : 'My subjects', '${state.subjects.length}', 'Theory and lab'),
      ('Timetable', state.timetable == null ? 'Not set' : 'Set', state.yearName),
      ('Course file items', '${state.items.length}', '$done with documents'),
      if (state.isAdmin) ('Departments', '${state.departments.length}', 'In the college'),
      if (state.isHead) ('Faculty logins', '${state.faculty.length}', state.departmentName),
    ];
    return LargePage(
      title: 'Dashboard',
      onRefresh: () => attempt(context, state.reload),
      actions: [AiButton(onTap: () => openAssistant(context))],
      children: [
        if (state.deptId == null)
          Empty(CupertinoIcons.building_2_fill, 'No department yet',
              state.isAdmin ? 'Open Faculty and add the first department.' : 'Ask your admin to add you to a department.',
              action: state.isAdmin ? Button('Go to Faculty', onTap: () => onGo(Section.faculty)) : null)
        else ...[
          Panel(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Course file progress', style: t(context, Type.title)),
                  const SizedBox(height: 4),
                  Text('$done of ${state.items.length} items have documents', style: t(context, Type.subhead, color: P.secondary)),
                ]),
              ),
              const SizedBox(width: 14),
              Ring(
                  value: progress,
                  center: '${(progress * 100).round()}%',
                  label: '${(progress * 100).round()} percent of course file items have documents'),
            ]),
          ),
          LayoutBuilder(builder: (context, box) {
            final columns = box.maxWidth >= 640 ? stats.length : 2;
            final width = (box.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final (title, value, note) in stats)
                SizedBox(
                  width: width,
                  child: Panel(
                    padding: const EdgeInsets.all(14),
                    child: MergeSemantics(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: t(context, Type.footnote, color: P.secondary)),
                        Text(value, style: t(context, Type.large)),
                        Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(context, Type.footnote, color: P.secondary)),
                      ]),
                    ),
                  ),
                ),
            ]);
          }),
          if (!state.isAdmin && state.available.isNotEmpty)
            Group(header: 'Subjects you can take', children: [
              Tile(
                title: '${state.available.length} subject${state.available.length == 1 ? '' : 's'} without a teacher',
                subtitle: 'Choose yours in Subjects',
                leading: Icon(CupertinoIcons.book_fill, color: c(context, P.accent)),
                onTap: () => onGo(Section.subjects),
              ),
            ]),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Quick actions', style: t(context, Type.headline)),
              const SizedBox(height: 6),
              Text(
                state.isAdmin
                    ? 'Add departments, HODs and teachers, and manage everything in the selected department.'
                    : state.isHod
                        ? 'Create subjects, add teachers, upload items 1 to 3 and manage outcomes and the timetable.'
                        : 'Choose your subjects, upload your course file documents and enter marks.',
                style: t(context, Type.subhead, color: P.secondary),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 10, runSpacing: 10, children: [
                Button('Open subjects', icon: CupertinoIcons.folder_fill, onTap: () => onGo(Section.subjects)),
                if (state.isHead)
                  Button('Manage logins', kind: Kind.tinted, icon: CupertinoIcons.person_badge_plus, onTap: () => onGo(Section.faculty)),
                Button('Export dossier', kind: Kind.tinted, icon: CupertinoIcons.arrow_down_doc,
                    onTap: state.subjects.isEmpty ? null : () => exportDossier(context)),
              ]),
            ]),
          ),
        ],
      ],
    );
  }
}
