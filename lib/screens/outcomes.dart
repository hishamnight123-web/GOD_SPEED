import 'package:flutter/cupertino.dart';

import '../io/importers.dart';
import '../io/sheets.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'course_file.dart';

/// Course file item 5: the CO statements, their PO/PSO mapping and the attached documents.
class OutcomesScreen extends StatelessWidget {
  const OutcomesScreen(this.itemId, {super.key});
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.items.where((i) => i.id == itemId);
    if (match.isEmpty) {
      return const CupertinoPageScaffold(navigationBar: CupertinoNavigationBar(), child: Center(child: Text('This item was removed.')));
    }
    final item = match.first;
    final subjectId = item.subjectId;
    return LargePage(
      title: 'Outcomes',
      onRefresh: () => attempt(context, state.reload),
      children: [
        Text(item.title, style: t(context, Type.title)),
        FilesSection(itemId),
        OutcomesList(subjectId),
      ],
    );
  }
}

/// The course outcomes of a subject: tap one to open it in full. The HOD adds or imports them.
class OutcomesList extends StatelessWidget {
  const OutcomesList(this.subjectId, {super.key});
  final String subjectId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final outcomes = state.outcomesOf(subjectId);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Heading('Course outcomes (${outcomes.length})'),
          if (outcomes.isEmpty)
            Empty(CupertinoIcons.list_bullet, 'No course outcomes',
                state.isHead ? 'Add them one by one or import a sheet.' : 'The HOD has not added them yet.')
          else
            Group(children: [
              for (final o in outcomes)
                Tile(
                  title: '${o.code}  ${o.title}',
                  subtitle: [if (o.bloom.isNotEmpty) o.bloom, '${o.po.length} PO/PSO mapped'].join(' · '),
                  onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => OutcomeScreen(o.id))),
                ),
            ]),
          if (state.isHead) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              Button('Add outcome', icon: CupertinoIcons.add, onTap: () => editOutcome(context, subjectId, null)),
              Button('Import sheet', kind: Kind.tinted, icon: CupertinoIcons.arrow_up_doc, onTap: () async {
                final file = await pickFile(extensions: ['xlsx', 'csv']);
                if (file == null || !context.mounted) return;
                await attempt(context, () async {
                  final rows = parseOutcomes(readSpreadsheet(file.$1, file.$2));
                  if (rows == null) {
                    throw const FormatException('Needs columns "CO" and "Description" (or "Title"), with CO1, CO2… rows.');
                  }
                  await state.importOutcomes(subjectId, rows);
                }, 'Outcomes imported');
              }),
            ]),
          ],
        ]);
  }
}

/// One outcome in full: statement, Bloom's level, PO/PSO mapping and justification.
class OutcomeScreen extends StatelessWidget {
  const OutcomeScreen(this.outcomeId, {super.key});
  final String outcomeId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.outcomes.where((o) => o.id == outcomeId);
    if (match.isEmpty) {
      return const CupertinoPageScaffold(navigationBar: CupertinoNavigationBar(), child: Center(child: Text('This outcome was removed.')));
    }
    final o = match.first;
    final mapped = [for (final p in poKeys) if (o.po[p] != null) p];
    return LargePage(
      title: o.code,
      actions: [if (state.isHead) IconAction(CupertinoIcons.pencil, 'Edit ${o.code}', () => editOutcome(context, o.subjectId, o))],
      children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.title.isEmpty ? o.code : o.title, style: t(context, Type.title)),
            if (o.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(o.description, style: t(context, Type.body, color: P.secondary)),
            ],
            if (o.bloom.isNotEmpty) ...[
              const SizedBox(height: 12),
              Badge("Bloom's level: ${o.bloom}", P.accent),
            ],
          ]),
        ),
        Group(
          header: 'PO / PSO mapping',
          footer: 'Level 3 is a strong link, 2 medium, 1 low.',
          children: [
            if (mapped.isEmpty) const Tile(title: 'No mapping yet'),
            for (final p in mapped) Tile(title: p, trailing: Badge('Level ${o.po[p]}', P.accent)),
          ],
        ),
        if (o.justification.isNotEmpty)
          Group(header: 'Justification', children: [Tile(title: o.justification)]),
      ],
    );
  }
}

Future<void> editOutcome(BuildContext context, String subjectId, Outcome? o) {
  final state = AppScope.of(context);
  final code = TextEditingController(text: o?.code ?? 'CO${state.outcomesOf(subjectId).length + 1}');
  final title = TextEditingController(text: o?.title);
  final description = TextEditingController(text: o?.description);
  final justification = TextEditingController(text: o?.justification);
  var bloom = o?.bloom ?? '';
  final po = {...?o?.po};
  return showSheet<void>(
    context,
    o == null ? 'Add outcome' : 'Edit ${o.code}',
    (sheet) => StatefulBuilder(
      builder: (context, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Field('Code', code),
        Field('Title', title),
        Field('Statement', description, lines: 3),
        Choice<String>("Bloom's level",
            value: bloom,
            options: ['', ...bloomLevels, if (bloom.isNotEmpty && !bloomLevels.contains(bloom)) bloom],
            name: (v) => v.isEmpty ? 'Not set' : v,
            onChanged: (v) => set(() => bloom = v)),
        Text('PO / PSO mapping. Tap to change: none, 1, 2, 3.', style: t(context, Type.footnote, color: P.secondary)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in poKeys)
            Button('$p  ${po[p] ?? '–'}', kind: po[p] == null ? Kind.plain : Kind.tinted, onTap: () => set(() {
                  final next = (po[p] ?? 0) + 1;
                  next > 3 ? po.remove(p) : po[p] = next;
                })),
        ]),
        const SizedBox(height: 14),
        Field('Mapping justification', justification, lines: 2),
        Button('Save', expand: true, onTap: () async {
          final ok = await attempt(context, () => state.saveOutcome(o, subjectId, {
                'code': code.text.trim().toUpperCase(), 'title': title.text.trim(),
                'description': description.text.trim(), 'bloom': bloom, 'po': po,
                'justification': justification.text.trim(),
              }), 'Outcome saved');
          if (ok && sheet.mounted) Navigator.pop(sheet);
        }),
        if (o != null) ...[
          const SizedBox(height: 10),
          Button('Delete outcome', kind: Kind.destructive, expand: true, onTap: () async {
            if (!await confirm(context, 'Delete ${o.code}?', 'Its PO mapping is deleted too.', 'Delete')) return;
            if (!context.mounted) return;
            final ok = await attempt(context, () => state.deleteOutcome(o));
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
        ],
      ]),
    ),
  );
}
