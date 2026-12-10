/// Small .xlsx / .csv reader and .xlsx writer (pure Dart).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

class SheetData {
  SheetData(this.name, this.rows, [this.merges = const []]);
  final String name;
  final List<List<String>> rows;

  /// Merged ranges as [firstRow, firstColumn, lastRow, lastColumn], zero based.
  /// A merged cell's text sits in its first cell; the others read as empty.
  final List<List<int>> merges;
}

List<SheetData> readSpreadsheet(String fileName, Uint8List bytes) {
  if (fileName.toLowerCase().endsWith('.xlsx')) return _readXlsx(bytes);
  var text = utf8.decode(bytes, allowMalformed: true);
  if (text.startsWith('﻿')) text = text.substring(1);
  return [SheetData(fileName, parseCsv(text))];
}

List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\n') {
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else if (c != '\r') {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) rows.add(row..add(cell.toString()));
  return rows;
}

int _column(String ref) {
  var n = 0;
  for (final u in ref.codeUnits) {
    if (u < 65 || u > 90) break;
    n = n * 26 + (u - 64);
  }
  return n - 1;
}

/// "C12" -> (11, 2).
(int, int)? _position(String ref) {
  final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref);
  return m == null ? null : (int.parse(m[2]!) - 1, _column(m[1]!));
}

List<SheetData> _readXlsx(Uint8List bytes) {
  final zip = ZipDecoder().decodeBytes(bytes);
  XmlDocument? doc(String path) {
    final f = zip.findFile(path);
    return f == null ? null : XmlDocument.parse(utf8.decode(f.content as List<int>));
  }

  String textOf(XmlElement e) => e.findAllElements('t').map((t) => t.innerText).join();

  final shared = [...?doc('xl/sharedStrings.xml')?.findAllElements('si').map(textOf)];
  final rels = {
    for (final r in doc('xl/_rels/workbook.xml.rels')!.findAllElements('Relationship'))
      r.getAttribute('Id'): r.getAttribute('Target')!,
  };
  final out = <SheetData>[];
  for (final s in doc('xl/workbook.xml')!.findAllElements('sheet')) {
    var target = rels[s.getAttribute('r:id')]!;
    target = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    final sheet = doc(target);
    if (sheet == null) continue;
    final rows = <List<String>>[];
    for (final r in sheet.findAllElements('row')) {
      final index = (int.tryParse(r.getAttribute('r') ?? '') ?? rows.length + 1) - 1;
      if (index > 5000) break;
      while (rows.length <= index) {
        rows.add([]);
      }
      final row = rows[index];
      for (final c in r.findElements('c')) {
        final col = _column(c.getAttribute('r') ?? '');
        final type = c.getAttribute('t');
        final v = c.getElement('v')?.innerText;
        String value;
        if (type == 'inlineStr') {
          value = textOf(c);
        } else if (v == null) {
          continue;
        } else if (type == 's') {
          value = shared[int.parse(v)];
        } else {
          value = v;
        }
        final at = col < 0 ? row.length : col;
        while (row.length <= at) {
          row.add('');
        }
        row[at] = value;
      }
    }
    final merges = <List<int>>[];
    for (final m in sheet.findAllElements('mergeCell')) {
      final ends = (m.getAttribute('ref') ?? '').split(':');
      if (ends.length != 2) continue;
      final a = _position(ends[0]), b = _position(ends[1]);
      if (a != null && b != null) merges.add([a.$1, a.$2, b.$1, b.$2]);
    }
    out.add(SheetData(s.getAttribute('name') ?? 'Sheet', rows, merges));
  }
  return out;
}

/// A formula cell with its precomputed value, so viewers show a number at once.
class Formula {
  Formula(this.f, [this.value]);
  final String f;
  final Object? value;
}

/// A bold cell.
class Bold {
  Bold(this.value);
  final Object? value;
}

/// A cell with a fill colour (ARGB hex such as "FFFFEB00"), borders, centring and wrapping.
class Styled {
  const Styled(this.value,
      {this.bold = false, this.fill, this.center = false, this.border = false, this.wrap = true, this.color, this.size, this.fmt});
  final Object? value;
  final bool bold, center, border, wrap;

  /// Cell fill and text colour as ARGB hex, and the font size in points.
  final String? fill, color;
  final int? size;

  /// Built-in number format id: 1 = 0, 2 = 0.00.
  final int? fmt;
}

/// A column chart over one row or column of a sheet, drawn natively by Excel.
class BarChart {
  const BarChart({
    required this.title,
    required this.categories,
    required this.values,
    required this.categoryRef,
    required this.valueRef,
    required this.fromCol,
    required this.fromRow,
    required this.toCol,
    required this.toRow,
    this.xTitle = '',
    this.yTitle = '',
    this.max = 3,
    this.color = '70AD47',
  });
  final String title, xTitle, yTitle, color;
  final List<String> categories;
  final List<num?> values;

  /// Absolute references such as 'PO ATT'!$B$20:$H$20.
  final String categoryRef, valueRef;
  final int fromCol, fromRow, toCol, toRow;
  final num max;
}

/// Merged ranges ([firstRow, firstColumn, lastRow, lastColumn]), column widths (characters)
/// and row heights (points) of one sheet.
class SheetLayout {
  const SheetLayout({this.merges = const [], this.widths = const {}, this.heights = const {}});
  final List<List<int>> merges;
  final Map<int, double> widths;
  final Map<int, double> heights;
}

String columnName(int i) => i < 26 ? String.fromCharCode(65 + i) : columnName(i ~/ 26 - 1) + columnName(i % 26);

String _esc(Object? v) => '$v'
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

class _Styles {
  final fonts = <String>[];
  final fills = <String>[];
  final xfs = <String>[];
  final _index = <String, int>{};

  int of(Styled s) {
    final key = '${s.bold}|${s.fill}|${s.center}|${s.border}|${s.wrap}|${s.color}|${s.size}|${s.fmt}';
    return _index.putIfAbsent(key, () {
      var fontId = s.bold ? 1 : 0;
      if (s.color != null || s.size != null) {
        final font = '<font>${s.bold ? '<b/>' : ''}<sz val="${s.size ?? 11}"/>'
            '${s.color == null ? '' : '<color rgb="${s.color}"/>'}<name val="Calibri"/></font>';
        var at = fonts.indexOf(font);
        if (at < 0) {
          fonts.add(font);
          at = fonts.length - 1;
        }
        fontId = at + 2;
      }
      var fillId = 0;
      if (s.fill != null) {
        var at = fills.indexOf(s.fill!);
        if (at < 0) {
          fills.add(s.fill!);
          at = fills.length - 1;
        }
        fillId = at + 2;
      }
      xfs.add('<xf xfId="0" fontId="$fontId" fillId="$fillId" borderId="${s.border ? 1 : 0}" numFmtId="${s.fmt ?? 0}" applyNumberFormat="1" '
          'applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
          '<alignment ${s.center ? 'horizontal="center" ' : ''}vertical="center"${s.wrap ? ' wrapText="1"' : ''}/></xf>');
      return xfs.length + 1; // 0 and 1 are the plain and bold styles
    });
  }
}

String _cell(String ref, Object? v, _Styles styles) {
  var style = '';
  if (v is Bold) {
    style = ' s="1"';
    v = v.value;
  } else if (v is Styled) {
    style = ' s="${styles.of(v)}"';
    v = v.value;
  }
  if (v == null || (v is String && v.isEmpty)) return style.isEmpty ? '' : '<c r="$ref"$style/>';
  if (v is Formula) {
    final cached = v.value;
    final isText = cached is String;
    return '<c r="$ref"$style${isText ? ' t="str"' : ''}><f>${_esc(v.f)}</f>'
        '${cached == null ? '' : '<v>${_esc(cached)}</v>'}</c>';
  }
  if (v is num && v.isFinite) return '<c r="$ref"$style><v>$v</v></c>';
  return '<c r="$ref"$style t="inlineStr"><is><t xml:space="preserve">${_esc(v)}</t></is></c>';
}

Uint8List writeXlsx(Map<String, List<List<Object?>>> sheets,
    {Map<String, SheetLayout> layouts = const {}, Map<String, BarChart> charts = const {}}) {
  final zip = Archive();
  void add(String path, String content) {
    final b = utf8.encode('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>$content');
    zip.addFile(ArchiveFile(path, b.length, b));
  }

  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const ct = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final names = sheets.keys.toList();
  final styles = _Styles();

  var n = 0;
  final chartParts = <int>[];
  for (final entry in sheets.entries) {
    n++;
    final rows = entry.value;
    final layout = layouts[entry.key] ?? const SheetLayout();
    final widths = <int, double>{};
    final body = StringBuffer();
    for (var r = 0; r < rows.length; r++) {
      final h = layout.heights[r];
      body.write('<row r="${r + 1}"${h == null ? '' : ' ht="$h" customHeight="1"'}>');
      for (var c = 0; c < rows[r].length; c++) {
        var v = rows[r][c];
        body.write(_cell('${columnName(c)}${r + 1}', v, styles));
        if (v is Bold) v = v.value;
        if (v is Styled) v = v.value;
        final len = v is Formula ? 8 : '${v ?? ''}'.length;
        // Long titles shouldn't stretch their column.
        if (len < 60 && len > (widths[c] ?? 8)) widths[c] = len.toDouble();
      }
      body.write('</row>');
    }
    for (final e in layout.widths.entries) {
      widths[e.key] = e.value - 2;
    }
    final cols = [
      for (final e in (widths.entries.toList()..sort((a, b) => a.key - b.key)))
        '<col min="${e.key + 1}" max="${e.key + 1}" width="${e.value + 2}" customWidth="1"/>'
    ];
    final merged = layout.merges.isEmpty
        ? ''
        : '<mergeCells count="${layout.merges.length}">${[
            for (final m in layout.merges) '<mergeCell ref="${columnName(m[1])}${m[0] + 1}:${columnName(m[3])}${m[2] + 1}"/>'
          ].join()}</mergeCells>';
    final chart = charts[entry.key];
    add('xl/worksheets/sheet$n.xml',
        '<worksheet xmlns="$main" xmlns:r="$rel">${cols.isEmpty ? '' : '<cols>${cols.join()}</cols>'}<sheetData>$body</sheetData>$merged'
        '${chart == null ? '' : '<drawing r:id="rId1"/>'}</worksheet>');
    if (chart != null) {
      chartParts.add(n);
      add('xl/worksheets/_rels/sheet$n.xml.rels',
          '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/drawing" Target="../drawings/drawing$n.xml"/></Relationships>');
      add('xl/drawings/drawing$n.xml', _drawingXml(chart));
      add('xl/drawings/_rels/drawing$n.xml.rels',
          '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/chart" Target="../charts/chart$n.xml"/></Relationships>');
      add('xl/charts/chart$n.xml', _chartXml(chart));
    }
  }

  add(
      '[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="$ct.sheet.main+xml"/>'
          '<Override PartName="/xl/styles.xml" ContentType="$ct.styles+xml"/>'
          '${[for (var i = 0; i < names.length; i++) '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" ContentType="$ct.worksheet+xml"/>'].join()}'
          '${[
    for (final k in chartParts)
      '<Override PartName="/xl/drawings/drawing$k.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>'
          '<Override PartName="/xl/charts/chart$k.xml" ContentType="application/vnd.openxmlformats-officedocument.drawingml.chart+xml"/>'
  ].join()}'
          '</Types>');
  add('_rels/.rels',
      '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  add(
      'xl/workbook.xml',
      '<workbook xmlns="$main" xmlns:r="$rel"><sheets>'
          '${[for (var i = 0; i < names.length; i++) '<sheet name="${_esc(names[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
          '</sheets><calcPr fullCalcOnLoad="1"/></workbook>');
  add(
      'xl/_rels/workbook.xml.rels',
      '<Relationships xmlns="$pkg">'
          '${[for (var i = 0; i < names.length; i++) '<Relationship Id="rId${i + 1}" Type="$rel/worksheet" Target="worksheets/sheet${i + 1}.xml"/>'].join()}'
          '<Relationship Id="rId${names.length + 1}" Type="$rel/styles" Target="styles.xml"/></Relationships>');
  add(
      'xl/styles.xml',
      '<styleSheet xmlns="$main"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
          '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
          '<fills count="${2 + styles.fills.length}"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
          '${[for (final f in styles.fills) '<fill><patternFill patternType="solid"><fgColor rgb="$f"/><bgColor indexed="64"/></patternFill></fill>'].join()}</fills>'
          '<borders count="2"><border/><border><left style="thin"><color rgb="FF222222"/></left><right style="thin"><color rgb="FF222222"/></right>'
          '<top style="thin"><color rgb="FF222222"/></top><bottom style="thin"><color rgb="FF222222"/></bottom><diagonal/></border></borders>'
          '<cellStyleXfs count="1"><xf/></cellStyleXfs>'
          '<cellXfs count="${2 + styles.xfs.length}"><xf xfId="0"/><xf xfId="0" fontId="1" applyFont="1"/>${styles.xfs.join()}</cellXfs></styleSheet>');
  return Uint8List.fromList(ZipEncoder().encode(zip));
}

String _drawingXml(BarChart c) => '<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" '
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><xdr:twoCellAnchor>'
    '<xdr:from><xdr:col>${c.fromCol}</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>${c.fromRow}</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from>'
    '<xdr:to><xdr:col>${c.toCol}</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>${c.toRow}</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:to>'
    '<xdr:graphicFrame macro=""><xdr:nvGraphicFramePr><xdr:cNvPr id="2" name="Chart 1"/><xdr:cNvGraphicFramePr/></xdr:nvGraphicFramePr>'
    '<xdr:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/></xdr:xfrm><a:graphic>'
    '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/chart">'
    '<c:chart xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" r:id="rId1"/>'
    '</a:graphicData></a:graphic></xdr:graphicFrame><xdr:clientData/></xdr:twoCellAnchor></xdr:wsDr>';

String _richTitle(String text, {bool rotate = false}) => text.isEmpty
    ? ''
    : '<c:title><c:tx><c:rich><a:bodyPr${rotate ? ' rot="-5400000" vert="horz"' : ''}/><a:p><a:r><a:t>${_esc(text)}</a:t></a:r></a:p></c:rich></c:tx>'
        '<c:overlay val="0"/></c:title>';

String _chartXml(BarChart c) {
  final cats = [for (var i = 0; i < c.categories.length; i++) '<c:pt idx="$i"><c:v>${_esc(c.categories[i])}</c:v></c:pt>'].join();
  final vals = [
    for (var i = 0; i < c.values.length; i++)
      if (c.values[i] != null) '<c:pt idx="$i"><c:v>${c.values[i]}</c:v></c:pt>'
  ].join();
  return '<c:chartSpace xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart" '
      'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><c:chart>'
      '${_richTitle(c.title)}<c:autoTitleDeleted val="0"/><c:plotArea><c:layout/>'
      '<c:barChart><c:barDir val="col"/><c:grouping val="clustered"/><c:varyColors val="0"/>'
      '<c:ser><c:idx val="0"/><c:order val="0"/><c:tx><c:v>Attainment</c:v></c:tx>'
      '<c:spPr><a:solidFill><a:srgbClr val="${c.color}"/></a:solidFill></c:spPr><c:invertIfNegative val="0"/>'
      '<c:dLbls><c:numFmt formatCode="0.00" sourceLinked="0"/><c:spPr><a:noFill/></c:spPr><c:showLegendKey val="0"/><c:showVal val="1"/>'
      '<c:showCatName val="0"/><c:showSerName val="0"/><c:showPercent val="0"/><c:showBubbleSize val="0"/></c:dLbls>'
      '<c:cat><c:strRef><c:f>${_esc(c.categoryRef)}</c:f><c:strCache><c:ptCount val="${c.categories.length}"/>$cats</c:strCache></c:strRef></c:cat>'
      '<c:val><c:numRef><c:f>${_esc(c.valueRef)}</c:f><c:numCache><c:formatCode>General</c:formatCode><c:ptCount val="${c.values.length}"/>$vals</c:numCache></c:numRef></c:val>'
      '</c:ser><c:gapWidth val="80"/><c:axId val="111"/><c:axId val="222"/></c:barChart>'
      '<c:catAx><c:axId val="111"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="b"/>'
      '${_richTitle(c.xTitle)}<c:numFmt formatCode="General" sourceLinked="0"/><c:majorTickMark val="out"/><c:minorTickMark val="none"/><c:tickLblPos val="nextTo"/>'
      '<c:crossAx val="222"/><c:crosses val="autoZero"/><c:auto val="1"/><c:lblAlgn val="ctr"/><c:lblOffset val="100"/><c:noMultiLvlLbl val="0"/></c:catAx>'
      '<c:valAx><c:axId val="222"/><c:scaling><c:orientation val="minMax"/><c:max val="${c.max}"/><c:min val="0"/></c:scaling><c:delete val="0"/><c:axPos val="l"/>'
      '<c:majorGridlines/>${_richTitle(c.yTitle, rotate: true)}<c:numFmt formatCode="General" sourceLinked="0"/><c:majorTickMark val="out"/><c:minorTickMark val="none"/>'
      '<c:tickLblPos val="nextTo"/><c:crossAx val="111"/><c:crosses val="autoZero"/><c:crossBetween val="between"/><c:majorUnit val="0.5"/></c:valAx>'
      '</c:plotArea><c:plotVisOnly val="1"/><c:dispBlanksAs val="gap"/></c:chart></c:chartSpace>';
}
