import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';

import '../io/sheets.dart';
import '../state.dart';
import '../theme.dart';
import '../timetable.dart';
import '../widgets.dart';

/// The timetable is a picture of the Excel sheet the HOD uploads, laid out like the printed
/// college timetable. Everyone can view and download it; only the HOD (and admin) can change it.
class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final table = state.timetable;
    final boundary = GlobalKey();

    return LargePage(
      title: 'Timetable',
      onRefresh: () => attempt(context, state.reload),
      children: [
        Text(
            state.isHead
                ? 'Download the Excel sheet, fill it in, and upload it. The picture below is made from it. Open it to fix a block\'s text.'
                : 'Set by your HOD. Download it as a picture.',
            style: t(context, Type.subhead, color: P.secondary)),
        if (table == null || table.isEmpty)
          Panel(
            child: Column(children: [
              const SizedBox(height: 8),
              Icon(CupertinoIcons.calendar, size: 34, color: c(context, P.secondary)),
              const SizedBox(height: 10),
              Text('No timetable yet', style: t(context, Type.headline)),
              const SizedBox(height: 4),
              Text(
                  state.isHead
                      ? 'Download the Excel sheet, type the subjects and teachers, then upload it.'
                      : 'Your HOD has not uploaded one for ${state.yearName}.',
                  textAlign: TextAlign.center,
                  style: t(context, Type.subhead, color: P.secondary)),
              const SizedBox(height: 8),
            ]),
          )
        else ...[
          Panel(
            padding: const EdgeInsets.all(8),
            // The whole picture is scaled to the screen width. The saved PNG is still full size.
            child: GestureDetector(
              onTap: () => _open(context),
              child: FittedBox(fit: BoxFit.fitWidth, child: RepaintBoundary(key: boundary, child: TimetableImage(table))),
            ),
          ),
          Text('Tap the timetable to open it and zoom.', style: t(context, Type.footnote, color: P.secondary)),
          Wrap(spacing: 10, runSpacing: 10, children: [
            Button('Download image', icon: CupertinoIcons.photo, onTap: () => _download(context, boundary)),
            Button('Open and zoom', kind: Kind.tinted, icon: CupertinoIcons.zoom_in, onTap: () => _open(context)),
          ]),
        ],
        if (state.isHead)
          Group(header: 'HOD', footer: 'In the sheet, merge cells to make a lab run over several periods, as in the picture.', children: [
            Tile(
              title: 'Download Excel sheet',
              subtitle: table == null ? 'Empty sheet in the same layout' : 'The current timetable, ready to edit',
              leading: Icon(CupertinoIcons.arrow_down_doc, color: c(context, P.accent)),
              onTap: () => attempt(context, () async {
                final sheet = table ?? Timetable.blank(college: state.collegeName, department: state.departmentName, year: state.yearName);
                await saveFile(context, 'Timetable ${state.yearName}.xlsx', timetableWorkbook(sheet));
              }),
            ),
            Tile(
              title: 'Upload Excel sheet',
              subtitle: table == null ? 'Creates the timetable' : 'Replaces the current timetable',
              leading: Icon(CupertinoIcons.arrow_up_doc, color: c(context, P.accent)),
              onTap: () => _upload(context, table != null),
            ),
          ]),
      ],
    );
  }

  void _open(BuildContext context) => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const _FullScreen()));

  Future<void> _download(BuildContext context, GlobalKey key) => attempt(context, () async {
        final object = key.currentContext?.findRenderObject();
        if (object is! RenderRepaintBoundary) throw StateError('The timetable is not on screen yet.');
        final image = await object.toImage(pixelRatio: 3);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('Could not make the image.');
        if (context.mounted) await saveFile(context, 'Timetable.png', data.buffer.asUint8List());
      });

  Future<void> _upload(BuildContext context, bool replacing) async {
    final state = AppScope.of(context);
    final file = await pickFile(extensions: ['xlsx', 'csv']);
    if (file == null || !context.mounted) return;
    if (replacing && !await confirm(context, 'Replace the timetable?', 'The current timetable is replaced by this sheet.', 'Replace')) return;
    if (!context.mounted) return;
    await attempt(context, () async {
      final parsed = parseTimetable(readSpreadsheet(file.$1, file.$2));
      if (parsed == null || parsed.isEmpty) {
        throw const FormatException('Could not read the sheet. Download the Excel sheet from this page and fill that in.');
      }
      await state.saveTimetable(parsed);
    }, 'Timetable updated');
  }
}

/// The timetable full screen: starts fitted to the screen, pinch or scroll to zoom, drag to move.
/// The HOD taps a block here to fix its text.
class _FullScreen extends StatefulWidget {
  const _FullScreen();
  @override
  State<_FullScreen> createState() => _FullScreenState();
}

class _FullScreenState extends State<_FullScreen> {
  final _controller = TransformationController();
  bool _placed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final table = state.timetable;
    if (table == null) {
      return const CupertinoPageScaffold(navigationBar: CupertinoNavigationBar(), child: Center(child: Text('No timetable.')));
    }
    final size = TimetableImage.sizeOf(table);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: const Text('Timetable'), previousPageTitle: 'Back',
          trailing: state.isHead ? const Text('Tap a block to edit', style: TextStyle(fontSize: 12)) : null),
      child: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final fit = (box.maxWidth / size.width).clamp(0.1, 1.5);
          if (!_placed) {
            _placed = true;
            // Fit the width, and sit in the middle when the picture is shorter than the screen.
            final dy = ((box.maxHeight - size.height * fit) / 2).clamp(0.0, double.infinity);
            _controller.value = Matrix4.identity()..translateByDouble(0, dy, 0, 1)..scaleByDouble(fit, fit, 1, 1);
          }
          return InteractiveViewer(
            transformationController: _controller,
            constrained: false,
            minScale: fit * 0.8,
            maxScale: 5,
            boundaryMargin: const EdgeInsets.all(120),
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: TimetableImage(table, onTapCell: state.isHead ? (r, c) => _editCell(context, table, r, c) : null),
            ),
          );
        }),
      ),
    );
  }

  Future<void> _editCell(BuildContext context, Timetable table, int row, int col) async {
    final state = AppScope.of(context);
    final at = table.cellAt(row, col);
    final r = table.rows[row];
    final v = await askText(context, '${r.day} · ${r.group} · ${table.columns[col].label.isEmpty ? table.columns[col].time : 'Period ${table.columns[col].label}'}',
        'Subject (teachers in brackets). Leave empty to clear.', initial: at?.text ?? '');
    if (v == null || !context.mounted) return;
    await attempt(context, () => state.setTimetableText(row, col, v), 'Saved');
  }
}

/// Fixed colours on purpose: the picture is saved and shared, so it must look the same
/// whatever appearance the app is in.
class TimetableImage extends StatelessWidget {
  const TimetableImage(this.table, {super.key, this.onTapCell});
  final Timetable table;

  /// Called with (row, column) when a block is tapped. Null makes the picture read-only.
  final void Function(int row, int col)? onTapCell;

  static const _ink = Color(0xFF222222), _white = Color(0xFFFFFFFF), _head = Color(0xFFEDEDED), _banner = Color(0xFFFF00FF);
  static const _dayW = 100.0, _groupW = 46.0, _wide = 126.0, _narrow = 80.0, _headH = 46.0, _rowH = 40.0, _lineH = 30.0, _notesH = 30.0, _pad = 14.0;

  static List<double> _colX(Timetable t) {
    final xs = <double>[_dayW + _groupW];
    for (var c = 0; c < t.columns.length; c++) {
      xs.add(xs.last + (t.narrow(c) ? _narrow : _wide));
    }
    return xs;
  }

  static Size sizeOf(Timetable t) {
    final top = t.heading.length * _lineH + _headH + t.rows.length * _rowH + (t.notes.isEmpty ? 0 : _notesH);
    return Size(_colX(t).last + _pad * 2, top + _pad * 2);
  }

  @override
  Widget build(BuildContext context) {
    final t = table;
    final xs = _colX(t);
    final size = sizeOf(t);
    final gridTop = t.heading.length * _lineH;
    final bodyTop = gridTop + _headH;

    TextStyle ts(double fs, {FontWeight w = FontWeight.w500}) =>
        TextStyle(inherit: false, fontSize: fs, color: _ink, fontWeight: w, height: 1.2, decoration: TextDecoration.none);

    Widget box(double x, double y, double w, double h, Widget child, {Color fill = _white, VoidCallback? onTap, bool alignLeft = false}) {
      Widget body = Container(
        alignment: alignLeft ? Alignment.centerLeft : Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(color: fill, border: const Border(right: BorderSide(color: _ink, width: 0.8), bottom: BorderSide(color: _ink, width: 0.8))),
        child: child,
      );
      if (onTap != null) body = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: body);
      return Positioned(left: x, top: y, width: w, height: h, child: body);
    }

    // Row position inside its day decides the fill colour.
    final groupIndex = <int>[];
    for (var r = 0; r < t.rows.length; r++) {
      groupIndex.add(r > 0 && t.rows[r].day == t.rows[r - 1].day ? groupIndex[r - 1] + 1 : 0);
    }
    Color fillOf(int r) => Color(groupFills[groupIndex[r] % groupFills.length]);

    final children = <Widget>[];
    final width = xs.last;

    // Heading lines.
    for (var i = 0; i < t.heading.length; i++) {
      final banner = i == t.heading.length - 1 && t.heading.length >= 3;
      children.add(box(0, i * _lineH, width, _lineH,
          Text(t.heading[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(banner ? 12 : (i == 1 ? 15 : 13), w: i == 1 ? FontWeight.w700 : FontWeight.w500)),
          fill: banner ? _banner : _white));
    }
    // Header row.
    children.add(box(0, gridTop, _dayW + _groupW, _headH, const SizedBox.shrink(), fill: _head));
    for (var c = 0; c < t.columns.length; c++) {
      final col = t.columns[c];
      children.add(box(xs[c], gridTop, xs[c + 1] - xs[c], _headH,
          Column(mainAxisSize: MainAxisSize.min, children: [
            if (col.label.isNotEmpty) Text(col.label, style: ts(12, w: FontWeight.w700), textAlign: TextAlign.center),
            if (col.time.isNotEmpty) Text(col.time, style: ts(11), textAlign: TextAlign.center),
          ]),
          fill: _head));
    }
    // Day names, merged down their rows, and the class column.
    var start = 0;
    for (var r = 1; r <= t.rows.length; r++) {
      if (r == t.rows.length || t.rows[r].day != t.rows[start].day) {
        children.add(box(0, bodyTop + start * _rowH, _dayW, (r - start) * _rowH, Text(t.rows[start].day, style: ts(13, w: FontWeight.w700), textAlign: TextAlign.center)));
        start = r;
      }
    }
    for (var r = 0; r < t.rows.length; r++) {
      children.add(box(_dayW, bodyTop + r * _rowH, _groupW, _rowH, Text(t.rows[r].group, style: ts(13, w: FontWeight.w700)), fill: fillOf(r)));
    }
    // Empty positions, then the blocks on top.
    for (var r = 0; r < t.rows.length; r++) {
      for (var c = 0; c < t.columns.length; c++) {
        if (t.cellAt(r, c) != null) continue;
        children.add(box(xs[c], bodyTop + r * _rowH, xs[c + 1] - xs[c], _rowH, const SizedBox.shrink(),
            onTap: onTapCell == null ? null : () => onTapCell!(r, c)));
      }
    }
    for (final cell in t.cells) {
      if (cell.r >= t.rows.length || cell.c >= t.columns.length) continue;
      final lastCol = (cell.c + cell.cs).clamp(1, t.columns.length), lastRow = (cell.r + cell.rs).clamp(1, t.rows.length);
      children.add(box(
          xs[cell.c], bodyTop + cell.r * _rowH, xs[lastCol] - xs[cell.c], (lastRow - cell.r) * _rowH,
          Text(cell.text, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(12, w: cell.isBreak ? FontWeight.w700 : FontWeight.w600)),
          fill: cell.isBreak ? _white : fillOf(cell.r),
          onTap: onTapCell == null ? null : () => onTapCell!(cell.r, cell.c)));
    }
    if (t.notes.isNotEmpty) {
      children.add(box(0, bodyTop + t.rows.length * _rowH, width, _notesH, Text(t.notes, style: ts(12)), alignLeft: true));
    }

    return Container(
      width: size.width,
      height: size.height,
      color: _white,
      padding: const EdgeInsets.all(_pad),
      child: Container(
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: _ink, width: 0.8), top: BorderSide(color: _ink, width: 0.8))),
        child: Stack(children: children),
      ),
    );
  }
}
