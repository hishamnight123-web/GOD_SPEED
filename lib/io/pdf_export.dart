/// The course dossier PDF.
library;

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../attainment.dart';
import '../models.dart';
import 'excel_export.dart';

/// The built-in PDF font covers Latin-1 only.
String latin(String s) => s
    .replaceAll(RegExp('[–—]'), '-')
    .replaceAll(RegExp('[‘’]'), "'")
    .replaceAll(RegExp('[“”]'), '"')
    .replaceAll('•', '·')
    .replaceAll(RegExp(r'[^\x09\x0A\x20-\x7E\xA0-\xFF]'), '?');

class DossierCourse {
  DossierCourse(this.subject, this.teacher, this.items, this.fileNames, this.outcomes, this.attainment);
  final Subject subject;
  final String teacher;
  final List<CourseItem> items;

  /// Document names per item id.
  final Map<String, List<String>> fileNames;
  final List<Outcome> outcomes;
  final AttainmentData attainment;
}

Future<Uint8List> dossierPdf(ReportInfo info, List<DossierCourse> courses) {
  final doc = pw.Document();
  String num2(num? v) => v == null ? '-' : v.toStringAsFixed(2);
  pw.Widget heading(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Text(latin(t), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)));
  pw.Widget table(List<String> head, List<List<String>> rows, [Map<int, pw.TableColumnWidth>? widths]) =>
      pw.TableHelper.fromTextArray(
        headers: head.map(latin).toList(),
        data: [for (final r in rows) r.map(latin).toList()],
        columnWidths: widths,
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellAlignment: pw.Alignment.centerLeft,
      );

  for (final c in courses) {
    final d = c.attainment;
    final used = poKeys.where((p) => c.outcomes.any((o) => o.po.containsKey(p))).toList();
    final done = c.items.where((i) => (c.fileNames[i.id] ?? const []).isNotEmpty).length;
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      maxPages: 100,
      footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('GOD-SPEED · Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8))),
      build: (_) => [
        pw.Center(child: pw.Text(latin(info.college.toUpperCase()), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text(latin('Department of ${info.department}'), style: const pw.TextStyle(fontSize: 11))),
        pw.SizedBox(height: 10),
        pw.Center(child: pw.Text('COURSE FILE DOSSIER', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 10),
        table(['Course', 'Details'], [
          ['Subject', '${c.subject.code} - ${c.subject.name}'],
          ['Type', c.subject.meta],
          ['Faculty', c.teacher],
          ['Term', info.term],
          ['Course file', '$done of ${c.items.length} items have documents'],
        ]),
        heading('Course file index'),
        table([
          'No.', 'Item', 'Uploaded by', 'Documents'
        ], [
          for (var i = 0; i < c.items.length; i++)
            [
              '${i + 1}',
              c.items[i].title,
              c.items[i].hodOnly ? 'HOD' : 'Teacher',
              (c.fileNames[c.items[i].id] ?? const []).isEmpty ? '-' : c.fileNames[c.items[i].id]!.join(', '),
            ],
        ], const {0: pw.FixedColumnWidth(28), 1: pw.FlexColumnWidth(3), 2: pw.FixedColumnWidth(62), 3: pw.FlexColumnWidth(2)}),
        if (c.outcomes.isNotEmpty) ...[
          heading('Course outcomes'),
          table(['CO', 'Statement', "Bloom's level"], [
            for (final o in c.outcomes) [o.code, '${o.title}. ${o.description}', o.bloom],
          ], const {0: pw.FixedColumnWidth(30), 1: pw.FlexColumnWidth(5), 2: pw.FlexColumnWidth(1)}),
          if (used.isNotEmpty) ...[
            heading('CO - PO/PSO mapping and justification'),
            table(['CO', ...used, 'Justification'], [
              for (final o in c.outcomes) [o.code, for (final p in used) '${o.po[p] ?? '-'}', o.justification],
            ]),
          ],
        ],
        heading('Attainment'),
        table(['Measure', 'Value'], [
          ['Target level', num2(d.targetLevel)],
          ['Internal assessment level (X)', num2(d.internalAttainment)],
          ['Board examination level (Y)', num2(d.boardAttainment)],
          ['Overall CO attainment (0.3X + 0.7Y)', num2(d.overall)],
          ['Target met', d.overall == null ? '-' : (d.overall! >= d.targetLevel ? 'Yes' : 'No')],
        ]),
        if (d.internal.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          table(['CO', 'Students at 50% or above', 'Level'], [
            for (final co in d.coCodes)
              [co, '${num2(d.coPassPct(co))}%', d.coPassPct(co) == null ? '-' : '${d.internalLevel(d.coPassPct(co)!)}'],
          ]),
        ],
        if (used.isNotEmpty && d.attainmentForPo != null) ...[
          heading('PO/PSO attainment'),
          table(used, [
            [for (final p in used) num2(d.poAverage(p, c.outcomes))],
          ]),
        ],
        pw.SizedBox(height: 40),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('Faculty signature', style: const pw.TextStyle(fontSize: 10)),
          pw.Text('Head of Department', style: const pw.TextStyle(fontSize: 10)),
        ]),
      ],
    ));
  }
  return doc.save();
}
