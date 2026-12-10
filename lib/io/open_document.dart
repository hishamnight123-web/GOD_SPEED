import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../backend/backend.dart';
import '../models.dart';
import '../widgets.dart';

/// Opens any uploaded document the way the device would: on a phone it is handed to whatever
/// app installed there reads that type (PDF reader, Sheets, Word, gallery…); in a browser it
/// opens in a new tab (PDFs and images show in place, other types download).
Future<void> openDocument(BuildContext context, Backend backend, ItemFile f) async {
  if (kIsWeb) {
    final link = await backend.signedUrl(f.path);
    if (link != null) {
      final ok = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      if (!ok) throw AppError('The browser blocked the new tab. Allow pop-ups for this site and try again.');
      return;
    }
    final bytes = await backend.downloadFile(f.path);
    if (context.mounted) await saveFile(context, f.name, bytes);
    return;
  }
  final bytes = await backend.downloadFile(f.path);
  final folder = Directory('${(await getTemporaryDirectory()).path}/${f.id}');
  await folder.create(recursive: true);
  final file = File('${folder.path}/${f.name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_')}');
  await file.writeAsBytes(bytes, flush: true);
  final result = await OpenFile.open(file.path);
  if (result.type == ResultType.noAppToOpen) {
    throw AppError('No app on this phone can open "${f.name}". Install one that reads this type, or use Save a copy.');
  }
  if (result.type != ResultType.done) throw AppError('Could not open "${f.name}": ${result.message}');
}
