import 'package:flutter/cupertino.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'assistant.dart';
import 'years.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user!;
    return LargePage(
      title: 'Profile',
      children: [
        Panel(
          child: Row(children: [
            Initials(user.initials, size: 72),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.fullName, style: t(context, Type.title)),
                Text('${user.roleLabel}${user.isAdmin ? '' : ' · ${state.departmentName}'}',
                    style: t(context, Type.subhead, color: P.accent)),
                Text(state.collegeName, style: t(context, Type.footnote, color: P.secondary)),
              ]),
            ),
          ]),
        ),
        Group(children: [
          Tile(
            title: 'Academic year',
            subtitle: state.years.isEmpty ? 'None yet' : state.yearName,
            trailing: Icon(CupertinoIcons.chevron_up_chevron_down, size: 16, color: c(context, P.secondary)),
            onTap: state.years.isEmpty && !state.isHead ? null : () => pickYear(context),
          ),
          Tile(
              title: 'Access level',
              subtitle: user.isAdmin
                  ? 'Add departments, HODs and teachers. Full control of everything.'
                  : user.isHod
                      ? 'Add teachers, create subjects and academic years, upload items 1–3, set the timetable.'
                      : 'Choose your subjects, upload your course file items and enter marks.'),
          Tile(
            title: 'Change password',
            onTap: () async {
              final p = await askText(context, 'Change password', 'New password (8+ characters)');
              if (p == null || !context.mounted) return;
              if (p.length < 8) return toast(context, 'Use at least 8 characters.', error: true);
              await attempt(context, () => state.backend.changePassword(p), 'Password changed');
            },
          ),
          Tile(title: 'GOD-SPEED Assistant', onTap: () => openAssistant(context)),
        ]),
        if (state.backend.isDemo)
          Text('Offline demo mode: data is stored only on this device.', style: t(context, Type.footnote, color: P.secondary)),
        Button('Log out', kind: Kind.destructive, expand: true, onTap: () => attempt(context, state.signOut)),
      ],
    );
  }
}
