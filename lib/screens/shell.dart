import 'package:flutter/cupertino.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'faculty.dart';
import 'home.dart';
import 'landing.dart';
import 'profile.dart';
import 'subjects.dart';
import 'timetable.dart';

enum Section { home, subjects, timetable, faculty, profile }

const _meta = {
  Section.home: ('Dashboard', 'Home', CupertinoIcons.square_grid_2x2_fill),
  Section.subjects: ('Subjects', 'Subjects', CupertinoIcons.book_fill),
  Section.timetable: ('Timetable', 'Timetable', CupertinoIcons.calendar),
  Section.faculty: ('Faculty & Logins', 'Faculty', CupertinoIcons.person_2_fill),
  Section.profile: ('Profile', 'Profile', CupertinoIcons.person_crop_circle_fill),
};

/// Tab bar on phones, sidebar on tablets and the web.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _current = Section.home;
  void _go(Section s) => setState(() => _current = s);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final sections = [for (final s in Section.values) if (s != Section.faculty || state.isHead) s];
    final current = sections.contains(_current) ? _current : Section.home;
    final pages = IndexedStack(index: sections.indexOf(current), children: [
      for (final s in sections)
        switch (s) {
          Section.home => HomeScreen(onGo: _go),
          Section.subjects => const SubjectsScreen(),
          Section.timetable => const TimetableScreen(),
          Section.faculty => const FacultyScreen(),
          Section.profile => const ProfileScreen(),
        },
    ]);

    if (MediaQuery.sizeOf(context).width >= 860) {
      return CupertinoPageScaffold(
        child: Row(children: [
          Container(
            width: 260,
            color: c(context, P.card),
            child: SafeArea(
              child: ListView(padding: const EdgeInsets.all(14), children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    const Mark(),
                    const SizedBox(width: 10),
                    Text('GOD-SPEED', style: t(context, Type.headline, weight: FontWeight.w800)),
                  ]),
                ),
                const SizedBox(height: 10),
                for (final s in sections)
                  Semantics(
                    selected: s == current,
                    child: Pressable(
                      onTap: () => _go(s),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: s == current ? c(context, P.accent).withValues(alpha: 0.14) : null,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          Icon(_meta[s]!.$3, size: 20, color: c(context, P.accent)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(_meta[s]!.$1,
                                style: t(context, Type.subhead, weight: s == current ? FontWeight.w700 : null)),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          Container(width: 0.6, color: c(context, P.separator)),
          Expanded(
            // Pages size their margins from the width they actually get.
            child: LayoutBuilder(
              builder: (context, box) => MediaQuery(
                data: MediaQuery.of(context).copyWith(size: Size(box.maxWidth, box.maxHeight)),
                child: pages,
              ),
            ),
          ),
        ]),
      );
    }

    final media = MediaQuery.of(context);
    return Stack(children: [
      Positioned.fill(child: pages),
      if (media.viewInsets.bottom == 0)
        Positioned(
          left: 12,
          right: 12,
          bottom: media.padding.bottom + 8,
          child: Glass(
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Row(children: [
                for (final s in sections)
                  Expanded(
                    child: Semantics(
                      selected: s == current,
                      child: Pressable(
                        onTap: () => _go(s),
                        scale: 0.92,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 50),
                          decoration: BoxDecoration(
                            color: s == current ? c(context, P.accent).withValues(alpha: 0.14) : null,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(_meta[s]!.$3, size: 22, color: c(context, s == current ? P.accent : P.secondary)),
                            Text(_meta[s]!.$2,
                                maxLines: 1,
                                textScaler: media.textScaler.clamp(maxScaleFactor: 1.3),
                                style: t(context, Type.footnote,
                                        color: s == current ? P.accent : P.secondary, weight: FontWeight.w600)
                                    .copyWith(fontSize: 11)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
    ]);
  }
}
