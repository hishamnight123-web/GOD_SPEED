import 'package:flutter/cupertino.dart';

import '../models.dart';
import '../sky.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

const _features = [
  (CupertinoIcons.book_fill, 'Subjects', 'Add and manage your assigned subjects and syllabus execution.'),
  (CupertinoIcons.folder_fill, 'Course files', 'Track all 22 course file items, lesson notes, and attach documents.'),
  (CupertinoIcons.chart_bar_alt_fill, 'Course outcomes', 'Keep CO/PO attainment records and Bloom\'s taxonomy mapping in one place.'),
  (CupertinoIcons.person_2_fill, 'HOD control', 'Admin adds HODs and teachers. HODs add teachers and create subjects, years and the timetable.'),
];

const _promises = [
  ('Less paperwork', 'Replace paper clutter with one consistent set of academic records.'),
  ('Records that stay', 'CO/PO outcomes and series evaluation marks are kept together.'),
  ('One department view', 'Subjects, course files, outcomes and timetable for each department in one place.'),
];

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void login() => showSheet<void>(context, 'Faculty Login', (_) => const LoginForm());
    final error = AppScope.of(context).bootError;
    final narrow = MediaQuery.sizeOf(context).width < 560;
    return nightTheme(
      context,
      Builder(
        builder: (context) => CupertinoPageScaffold(
          backgroundColor: const Color(0xFF070B1A),
          child: NightSky(
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Mark(size: 30),
                        const SizedBox(width: 10),
                        Expanded(child: Text('GOD-SPEED', style: t(context, Type.headline, weight: FontWeight.w800))),
                        Button('Log in', kind: Kind.tinted, onTap: login),
                      ]),
                      const SizedBox(height: 44),
                      const Wrap(spacing: 8, runSpacing: 8, children: [
                        Pill('GPTC Palakkad', icon: CupertinoIcons.location_solid),
                        Pill('Computer Hardware Engineering'),
                        Pill('Faculty portal 2026-27', icon: CupertinoIcons.sparkles),
                      ]),
                      const SizedBox(height: 22),
                      Semantics(
                        header: true,
                        child: Text('COURSE FILES,\nDONE AT SPEED.',
                            style: t(context, Type.hero).copyWith(
                                fontSize: narrow ? 40 : 66, letterSpacing: narrow ? -1.6 : -2.8, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'One place for subjects, course files and academic records, so teachers spend less time on paperwork.',
                        style: t(context, Type.title, color: P.secondary, weight: FontWeight.w400),
                      ),
                      const SizedBox(height: 28),
                      Button('Open Faculty Portal', icon: CupertinoIcons.arrow_right, onTap: login),
                      if (error != null) ...[
                        const SizedBox(height: 16),
                        Text(error, style: t(context, Type.subhead, color: P.bad)),
                      ],
                      const SizedBox(height: 48),
                      LayoutBuilder(builder: (context, box) {
                        final width = box.maxWidth >= 620 ? (box.maxWidth - 14) / 2 : box.maxWidth;
                        return Wrap(spacing: 14, runSpacing: 14, children: [
                          for (final (icon, title, body) in _features)
                            SizedBox(
                              width: width,
                              child: Pressable(
                                onTap: login,
                                child: Panel(
                                  blur: true,
                                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Icon(icon, color: c(context, P.accent), size: 28),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(title, style: t(context, Type.headline)),
                                        const SizedBox(height: 4),
                                        Text(body, style: t(context, Type.subhead, color: P.secondary)),
                                      ]),
                                    ),
                                  ]),
                                ),
                              ),
                            ),
                        ]);
                      }),
                      const SizedBox(height: 48),
                      const Eyebrow('The brief'),
                      const SizedBox(height: 4),
                      const Heading('Why GOD-SPEED'),
                      Group(blur: true, children: [for (final (title, body) in _promises) Tile(title: title, subtitle: body)]),
                      const SizedBox(height: 40),
                      Center(
                        child: Text(
                          'Government Polytechnic College, Palakkad · Computer Hardware Engineering\n'
                          'Ask your Head of Department for a login.\n© 2026 GOD-SPEED Faculty Portal',
                          textAlign: TextAlign.center,
                          style: t(context, Type.footnote, color: P.secondary),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app mark: three strokes of speed.
class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 28});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _MarkPainter(c(context, P.accent)));
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = s.height * 0.16
      ..strokeCap = StrokeCap.round;
    for (final (y, from, to) in [(0.22, 0.36, 0.92), (0.50, 0.08, 0.80), (0.78, 0.24, 0.62)]) {
      canvas.drawLine(Offset(s.width * from, s.height * y), Offset(s.width * to, s.height * y), p);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}

class LoginForm extends StatefulWidget {
  const LoginForm({super.key});
  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _user = TextEditingController(), _password = TextEditingController();
  List<Json> _colleges = [];
  String? _college, _error;
  bool _busy = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load() async {
    final backend = AppScope.of(context).backend;
    try {
      final list = await backend.colleges();
      if (!mounted) return;
      setState(() {
        _colleges = list;
        _college = list.isEmpty ? null : '${list.first['id']}';
        _error = list.isEmpty ? 'No institution is set up yet. Run supabase/schema.sql and add one.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_user.text.trim().isEmpty || _password.text.isEmpty || _college == null) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    try {
      await state.signIn(_user.text, _password.text, _college!);
      navigator.popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = AppScope.of(context).backend.isDemo;
    String name(String id) => '${_colleges.firstWhere((e) => e['id'] == id)['name']}';
    return AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_college != null)
          Choice<String>('Institution',
              value: _college!,
              options: [for (final e in _colleges) '${e['id']}'],
              name: name,
              onChanged: (v) => setState(() => _college = v)),
        Field('Username', _user, autofill: const [AutofillHints.username]),
        Field('Password', _password, obscure: true, autofill: const [AutofillHints.password], onSubmitted: (_) => _submit()),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(liveRegion: true, child: Text(_error!, style: t(context, Type.subhead, color: P.bad))),
          ),
        _busy
            ? const Center(child: Padding(padding: EdgeInsets.all(12), child: CupertinoActivityIndicator()))
            : Button('Enter Portal', expand: true, onTap: _submit),
        if (demo) ...[
          const SizedBox(height: 16),
          Text('Offline demo: data stays on this device. Tap to fill:', style: t(context, Type.footnote, color: P.secondary)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (label, u, p) in [('Admin demo', 'admin', 'admin123'), ('HOD demo', 'hod', 'hod123'), ('Teacher demo', 'teacher', 'teacher@123')])
              Button(label, kind: Kind.tinted, onTap: () {
                _user.text = u;
                _password.text = p;
              }),
          ]),
        ],
      ]),
    );
  }
}
