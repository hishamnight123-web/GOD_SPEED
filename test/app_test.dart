import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:god_speed/attainment.dart';
import 'package:god_speed/backend/local_backend.dart';
import 'package:god_speed/io/importers.dart';
import 'package:god_speed/io/sheets.dart';
import 'package:god_speed/main.dart';
import 'package:god_speed/state.dart';
import 'package:god_speed/timetable.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('attainment follows 0.3X + 0.7Y', () {
    final d = AttainmentData(
      assessments: [Assessment('Test 1', 'CO1', 20)],
      internal: [InternalRow('1', 'A', [15]), InternalRow('2', 'B', [12])],
      board: [BoardRow('1', '', 'A', 'P', 'A'), BoardRow('2', '', 'B', 'P', 'F')],
    );
    expect(d.internalAttainment, 3);
    expect(d.boardAttainment, 0);
    expect(d.overall, closeTo(0.9, 1e-9));
    expect(d.targetLevel, closeTo(1.8, 1e-9));
  });

  test('cut-offs are editable and survive saving', () {
    final d = AttainmentData(
      assessments: [Assessment('Test 1', 'CO1', 20)],
      internal: [InternalRow('1', 'A', [15]), InternalRow('2', 'B', [12])],
    );
    expect(d.internalLevel(75), 2);
    d.internalCuts = [50, 60, 70];
    d.passMark = 70;
    final back = AttainmentData.fromJson(d.toJson());
    expect(back.internalLevel(75), 3);
    expect(back.coPassPct('CO1'), 50); // only the 75% student reaches 70
    expect(back.averageCoPct, 50);
  });

  test('Google Forms scores import and survive an xlsx round trip', () {
    final bytes = writeXlsx({
      'Form': [
        ['Timestamp', 'Score', 'Name', 'Roll No'],
        ['1/2/2026 10:00', '8 / 10', 'Asha', 1],
      ]
    });
    final m = parseMarks(readSpreadsheet('a.xlsx', Uint8List.fromList(bytes)))!;
    expect(m.columns.single.max, 10);
    final d = AttainmentData();
    m.applyTo(d);
    expect(d.internal.single.marks, [8]);
  });

  test('timetable sheet keeps merged blocks and lunch break', () {
    final t = demoTimetable(college: 'College', department: 'Dept', year: '2026-2027');
    final back = parseTimetable(readSpreadsheet('t.xlsx', timetableWorkbook(t)))!;
    expect(back.rows.length, 15);
    expect(back.columns.length, 8);
    expect(back.cells.length, t.cells.length);
    final lab = back.cellAt(1, 0)!;
    expect(lab.text, 'OOP LAB(mmv,sk,ss)');
    expect(lab.cs, 4);
    expect(back.cellAt(0, 4)!.rs, 12);
    expect(back.withText(0, 0, '').cellAt(0, 0), isNull);
  });

  test('a blank timetable sheet is recognised as empty', () {
    final blank = Timetable.blank(college: 'C', department: 'D', year: '2026-27');
    final back = parseTimetable(readSpreadsheet('b.xlsx', timetableWorkbook(blank)))!;
    expect(back.isEmpty, isTrue);
  });

  test('items 1-3 uploaded by the HOD are visible to the department teachers', () async {
    SharedPreferences.setMockInitialValues({});
    final backend = LocalBackend();
    final hod = AppState(backend);
    await hod.boot();
    final college = (await backend.colleges()).first['id'] as String;
    await hod.signIn('hod', 'hod123', college);
    final subject = hod.subjects.firstWhere((s) => s.code == '4131');
    final item = hod.itemsOf(subject.id).first;
    expect(item.isShared, isTrue);
    await hod.addFiles(item, [('vision.pdf', Uint8List.fromList([1, 2, 3]))]);
    expect(hod.filesOf(item.id).length, 1);

    final teacher = AppState(backend);
    await teacher.boot();
    await teacher.signIn('teacher', 'teacher@123', college);
    final copy = teacher.items.firstWhere((i) => i.title == item.title);
    expect(teacher.filesOf(copy.id).map((f) => f.name), ['vision.pdf']);
    expect(teacher.canWrite(copy), isFalse);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  for (final (label, size) in [('phone', const Size(360, 740)), ('web', const Size(1280, 800))]) {
    for (final (user, pass) in [('admin', 'admin123'), ('hod', 'hod123'), ('teacher', 'teacher@123')]) {
      testWidgets('$user can open every section on $label', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final backend = LocalBackend();
        final state = AppState(backend);
        await state.boot();
        await tester.pumpWidget(GodSpeedApp(state));
        await settle(tester);
        expect(find.text('Open Faculty Portal'), findsOneWidget);

        final college = (await backend.colleges()).first['id'] as String;
        await state.signIn(user, pass, college);
        await settle(tester);
        final head = user != 'teacher';
        for (final tab in ['Subjects', 'Timetable', if (head) 'Faculty', 'Profile']) {
          final name = label == 'web' && tab == 'Faculty' ? 'Faculty & Logins' : tab;
          await tester.tap(find.text(name).last);
          await settle(tester);
          expect(tester.takeException(), isNull, reason: tab);
        }
        if (head) {
          await tester.tap(find.text('Subjects').last);
          await settle(tester);
          await tester.tap(find.text('4131').first);
          await settle(tester);
          for (final tab in ['Outcomes', 'Attainment', 'Course file']) {
            await tester.tap(find.text(tab));
            await settle(tester);
            expect(tester.takeException(), isNull, reason: tab);
          }
        }
      });
    }
  }
}
