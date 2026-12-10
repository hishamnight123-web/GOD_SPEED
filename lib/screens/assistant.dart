import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;

import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

/// Placeholder assistant. To connect an AI later, deploy an endpoint that accepts
/// {"question": ..., "role": ...} and returns {"reply": ...}, then build with
/// --dart-define=ASSISTANT_URL=https://...  Keep AI API keys on that server.
const _assistantUrl = String.fromEnvironment('ASSISTANT_URL');

Future<void> openAssistant(BuildContext context) =>
    showSheet<void>(context, 'GOD-SPEED Assistant', (_) => const _Chat());

String builtInReply(String question, AppState s) {
  final q = question.toLowerCase();
  bool has(List<String> words) => words.any(q.contains);
  if (has(['password', 'login', 'teacher'])) {
    return s.isHead
        ? 'Open Faculty to add a login, change permissions, reset a password or delete a login.'
        : 'Change your password in Profile. If you are locked out, ask your HOD to reset it.';
  }
  if (has(['attainment', 'mark', 'excel', 'google form', 'import'])) {
    return 'Open a subject, then Attainment. Import marks or results from .xlsx or .csv, then export the CO-PO workbook.';
  }
  if (has(['course', 'file', 'upload'])) {
    final done = s.itemsWithFiles;
    return '$done of ${s.items.length} course file items have documents. Open a subject, tap an item, then upload.';
  }
  if (has(['timetable', 'period'])) return 'The Timetable tab shows the timetable picture. The HOD uploads an Excel sheet; everyone can download the image.';
  return 'I can help with course files, uploads, attainment, imports, timetable and logins.';
}

class _Chat extends StatefulWidget {
  const _Chat();
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  final _input = TextEditingController();
  final _messages = <(bool, String)>[(false, 'Hi. Ask me about course files, attainment, the timetable or logins.')];
  bool _busy = false;

  Future<void> _send() async {
    final q = _input.text.trim();
    if (q.isEmpty || _busy) return;
    final state = AppScope.of(context);
    setState(() {
      _messages.add((true, q));
      _input.clear();
      _busy = true;
    });
    String reply;
    if (_assistantUrl.isEmpty) {
      reply = builtInReply(q, state);
    } else {
      try {
        final res = await http
            .post(Uri.parse(_assistantUrl),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({'question': q, 'role': state.user?.data['role']}))
            .timeout(const Duration(seconds: 30));
        reply = '${(jsonDecode(utf8.decode(res.bodyBytes)) as Map)['reply']}';
      } catch (_) {
        reply = 'The assistant is unreachable right now. ${builtInReply(q, state)}';
      }
    }
    if (mounted) {
      setState(() {
        _messages.add((false, reply));
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (mine, text) in _messages)
          Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: const BoxConstraints(maxWidth: 380),
              decoration: BoxDecoration(
                  color: c(context, mine ? P.accent : P.field), borderRadius: BorderRadius.circular(18)),
              child: Text(text, style: t(context, Type.subhead, color: mine ? P.onAccent : P.label)),
            ),
          ),
        if (_busy) const CupertinoActivityIndicator(),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: CupertinoTextField(
              controller: _input,
              placeholder: 'Ask a question',
              onSubmitted: (_) => _send(),
              padding: const EdgeInsets.all(13),
              style: t(context, Type.body),
              decoration: BoxDecoration(color: c(context, P.field), borderRadius: BorderRadius.circular(22)),
            ),
          ),
          IconAction(CupertinoIcons.arrow_up_circle_fill, 'Send', _send),
        ]),
      ]);
}
