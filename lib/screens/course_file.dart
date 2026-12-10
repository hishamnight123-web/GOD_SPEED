import 'dart:typed_data';

import 'package:flutter/cupertino.dart';

import '../io/open_document.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'outcomes.dart';

String _who(CourseItem i) => i.hodOnly ? 'HOD uploads' : 'Teacher uploads';

class CourseFileView extends StatelessWidget {
  const CourseFileView(this.subjectId, {super.key});
  final String subjectId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.itemsOf(subjectId);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (items.isEmpty)
        const Empty(CupertinoIcons.folder, 'No items', 'The HOD adds the course file items.')
      else
        Group(
          footer: 'Items 1–3 and the outcomes are uploaded by the HOD. The rest are uploaded by the subject teacher.',
          children: [
            for (var n = 0; n < items.length; n++)
              Tile(
                title: items[n].title,
                subtitle: items[n].isOutcomes
                    ? 'Course outcomes · ${state.outcomesOf(subjectId).length} · ${_who(items[n])}'
                    : '${state.filesOf(items[n].id).length} file${state.filesOf(items[n].id).length == 1 ? '' : 's'} · ${_who(items[n])}',
                leading: SizedBox(width: 26, child: Text('${n + 1}', style: t(context, Type.headline, color: P.accent))),
                trailing: state.hasFiles(items[n]) ? const Badge('Uploaded', P.good, icon: CupertinoIcons.checkmark_alt) : null,
                onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(
                    builder: (_) => items[n].isOutcomes ? OutcomesScreen(items[n].id) : ItemScreen(items[n].id))),
              ),
          ],
        ),
      if (state.isHead) ...[
        const SizedBox(height: 14),
        Button('Add item', icon: CupertinoIcons.add, kind: Kind.tinted, expand: true, onTap: () => editItem(context, subjectId, null)),
      ],
    ]);
  }
}

/// HOD and admin add or rename an item and choose who uploads to it.
Future<void> editItem(BuildContext context, String subjectId, CourseItem? item) {
  final state = AppScope.of(context);
  final title = TextEditingController(text: item?.title);
  var uploader = item?.uploader ?? 'teacher';
  return showSheet<void>(
    context,
    item == null ? 'Add item' : 'Edit item',
    (sheet) => StatefulBuilder(
      builder: (inner, set) => Column(children: [
        Field('Title', title),
        Choice<String>('Who uploads', value: uploader, options: const ['teacher', 'hod'],
            name: (v) => v == 'hod' ? 'HOD' : 'Teacher', onChanged: (v) => set(() => uploader = v)),
        Button('Save', expand: true, onTap: () async {
          if (title.text.trim().isEmpty) return toast(sheet, 'Enter a title.', error: true);
          final ok = await attempt(inner, () => item == null
              ? state.addItem(subjectId, title.text.trim(), uploader)
              : state.editItem(item, title.text.trim(), uploader), 'Saved');
          if (ok && sheet.mounted) Navigator.pop(sheet);
        }),
      ]),
    ),
  );
}

/// The documents of one item, with upload when the signed-in user may write to it.
class FilesSection extends StatefulWidget {
  const FilesSection(this.itemId, {super.key});
  final String itemId;
  @override
  State<FilesSection> createState() => _FilesSectionState();
}

class _FilesSectionState extends State<FilesSection> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.items.where((i) => i.id == widget.itemId);
    if (match.isEmpty) return const SizedBox.shrink();
    final item = match.first;
    final canWrite = state.canWrite(item);
    final files = state.filesOf(item.id);
    String by(ItemFile f) => state.teacherName(f.uploadedBy);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        Badge(_who(item), P.accent),
        if (item.isShared) Badge('Shared with the department', P.good),
        Badge(canWrite ? 'You can upload' : 'View only', canWrite ? P.good : P.secondary),
      ]),
      const SizedBox(height: 16),
      if (files.isEmpty)
        Empty(CupertinoIcons.doc, 'No documents yet',
            canWrite ? 'Upload the first document for this item.' : item.hodOnly ? 'The HOD has not uploaded anything here yet. Once they do, every teacher of the department sees it.' : 'The teacher has not uploaded anything here.')
      else
        Group(header: 'Documents (${files.length})', children: [
          for (final f in files)
            Tile(
              title: f.name,
              subtitle: [
                f.sizeLabel,
                if (f.created != null) '${f.created!.day}/${f.created!.month}/${f.created!.year}',
                by(f),
              ].join(' · '),
              leading: Icon(f.isImage ? CupertinoIcons.photo : CupertinoIcons.doc_fill, color: c(context, P.accent)),
              onTap: () => _openFile(context, f.id, canWrite),
            ),
        ]),
      if (canWrite) ...[
        const SizedBox(height: 14),
        _busy
            ? const Center(child: CupertinoActivityIndicator())
            : Button('Upload documents', icon: CupertinoIcons.arrow_up_doc_fill, expand: true, onTap: () async {
                final picked = await pickMany();
                if (picked.isEmpty || !mounted) return;
                setState(() => _busy = true);
                var saved = 0;
                final ok = await attempt(context, () async => saved = await state.addFiles(item, picked),
                    '${picked.length} document${picked.length == 1 ? '' : 's'} uploaded');
                if (!ok && saved > 0 && context.mounted) toast(context, '$saved of ${picked.length} saved.');
                if (mounted) setState(() => _busy = false);
              }),
      ],
    ]);
  }
}

Future<void> _openFile(BuildContext context, String fileId, bool canWrite) =>
    showSheet<void>(context, 'Document', (_) => _FileSheet(fileId, canWrite));

class _FileSheet extends StatefulWidget {
  const _FileSheet(this.fileId, this.canWrite);
  final String fileId;
  final bool canWrite;
  @override
  State<_FileSheet> createState() => _FileSheetState();
}

class _FileSheetState extends State<_FileSheet> {
  bool _busy = false;
  Uint8List? _preview;

  Future<bool> _run(Future<void> Function() work, [String? done]) async {
    setState(() => _busy = true);
    final ok = await attempt(context, work, done);
    if (mounted) setState(() => _busy = false);
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.files.where((f) => f.id == widget.fileId);
    if (match.isEmpty) return Text('This document was removed.', style: t(context, Type.subhead, color: P.secondary));
    final f = match.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(f.name, style: t(context, Type.headline)),
      Text('${f.sizeLabel} · ${state.teacherName(f.uploadedBy)}', style: t(context, Type.footnote, color: P.secondary)),
      if (_preview != null) ...[
        const SizedBox(height: 14),
        ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_preview!, fit: BoxFit.contain)),
      ],
      const SizedBox(height: 18),
      if (_busy)
        const Center(child: CupertinoActivityIndicator())
      else
        Wrap(spacing: 10, runSpacing: 10, children: [
          // Pictures show right here; everything else opens in the phone's own app for that type.
          if (!(f.isImage && _preview != null))
            Button('Open', icon: CupertinoIcons.eye, onTap: () => _run(() async {
                  if (f.isImage) {
                    final bytes = await state.backend.downloadFile(f.path);
                    if (mounted) setState(() => _preview = bytes);
                  } else {
                    await openDocument(context, state.backend, f);
                  }
                })),
          Button('Save a copy', kind: Kind.tinted, icon: CupertinoIcons.arrow_down_circle, onTap: () => _run(() async {
                final bytes = await state.backend.downloadFile(f.path);
                if (context.mounted) await saveFile(context, f.name, bytes);
              })),
          if (widget.canWrite) ...[
            Button('Rename', kind: Kind.tinted, icon: CupertinoIcons.pencil, onTap: () async {
              final name = await askText(context, 'Rename document', 'Name', initial: f.name);
              if (name != null && mounted) await _run(() => state.renameFile(f, name));
            }),
            Button('Delete', kind: Kind.destructive, icon: CupertinoIcons.trash, onTap: () async {
              if (!await confirm(context, 'Delete this document?', f.name, 'Delete') || !context.mounted) return;
              final navigator = Navigator.of(context);
              if (await _run(() => state.deleteFile(f), 'Deleted')) navigator.pop();
            }),
          ],
        ]),
    ]);
  }
}

/// One course file item: its documents, plus rename and delete for the HOD.
class ItemScreen extends StatelessWidget {
  const ItemScreen(this.itemId, {super.key});
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final match = state.items.where((i) => i.id == itemId);
    if (match.isEmpty) {
      return const CupertinoPageScaffold(navigationBar: CupertinoNavigationBar(), child: Center(child: Text('This item was removed.')));
    }
    final item = match.first;
    final number = state.itemsOf(item.subjectId).indexWhere((i) => i.id == itemId) + 1;
    return LargePage(
      title: 'Item $number',
      onRefresh: () => attempt(context, state.reload),
      actions: [
        if (state.isHead) IconAction(CupertinoIcons.pencil, 'Edit item', () => editItem(context, item.subjectId, item)),
        if (state.isHead)
          IconAction(CupertinoIcons.trash, 'Delete item', () async {
            if (!await confirm(context, 'Delete this item?', 'Its documents are deleted too.', 'Delete') || !context.mounted) return;
            final navigator = Navigator.of(context);
            if (await attempt(context, () => state.deleteItem(item), 'Item deleted')) navigator.pop();
          }),
      ],
      children: [
        Text(item.title, style: t(context, Type.title)),
        FilesSection(itemId),
      ],
    );
  }
}
