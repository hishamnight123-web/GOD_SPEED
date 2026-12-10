import 'package:flutter/cupertino.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

/// "2026-27" -> "2027-28", "2026" -> "2027".
String nextYearName(String? latest) {
  final m = RegExp(r'(\d{4})(?:\s*[-–/]\s*(\d{2,4}))?').firstMatch(latest ?? '');
  final now = DateTime.now().year;
  final year = m == null ? now : int.parse(m[1]!) + 1;
  if (m != null && m[2] == null) return '$year';
  return '$year-${((year + 1) % 100).toString().padLeft(2, '0')}';
}

/// Admin and HOD start a new academic year. The old years stay available in the picker.
Future<void> createYearSheet(BuildContext context) {
  final state = AppScope.of(context);
  final name = TextEditingController(text: nextYearName(state.years.isEmpty ? null : state.years.first.name));
  var copy = state.catalogue.isNotEmpty;
  return showSheet<void>(
    context,
    'New academic year',
    (sheet) => StatefulBuilder(
      builder: (inner, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Field('Academic year', name, hint: '2027-28'),
        if (state.catalogue.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(children: [
              Expanded(
                child: Text('Carry over subjects, course file index and outcomes. Teachers choose their subjects again; documents, marks and timetable start empty.',
                    style: t(inner, Type.footnote, color: P.secondary)),
              ),
              const SizedBox(width: 12),
              CupertinoSwitch(value: copy, onChanged: (v) => set(() => copy = v)),
            ]),
          ),
        Button('Create year', expand: true, onTap: () async {
          final n = name.text.trim();
          if (n.isEmpty) return toast(sheet, 'Enter the academic year.', error: true);
          final ok = await attempt(inner, () => state.createYear(n, copy: copy && state.catalogue.isNotEmpty), '$n created');
          if (ok && sheet.mounted) Navigator.pop(sheet);
        }),
      ]),
    ),
  );
}

/// Drop-down of academic years. Picking one switches every screen to that year's data.
Future<void> pickYear(BuildContext context) {
  final state = AppScope.of(context);
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (popup) => CupertinoActionSheet(
      title: const Text('Academic year'),
      message: const Text('Switch to see that year\'s subjects, files and timetable.'),
      actions: [
        for (final y in state.years)
          CupertinoActionSheetAction(
            isDefaultAction: y.id == state.yearId,
            onPressed: () {
              Navigator.pop(popup);
              attempt(context, () => state.selectYear(y.id));
            },
            child: Text(y.id == state.years.first.id ? '${y.name}  ·  latest' : y.name),
          ),
        if (state.isHead)
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(popup);
              createYearSheet(context);
            },
            child: const Text('New academic year…'),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(popup), child: const Text('Cancel')),
    ),
  );
}
