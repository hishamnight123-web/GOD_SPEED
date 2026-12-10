import 'package:flutter/cupertino.dart';

import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

/// Admin: departments, HODs and teachers. HOD: teachers of their own department.
class FacultyScreen extends StatelessWidget {
  const FacultyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final me = state.user!;
    bool canManage(Profile f) => f.id != me.id && (me.isAdmin || (me.isHod && !f.isHead));
    return LargePage(
      title: me.isAdmin ? 'Faculty & Logins' : 'Faculty',
      onRefresh: () => attempt(context, state.reload),
      actions: [IconAction(CupertinoIcons.person_badge_plus, 'Add login', () => _create(context))],
      children: [
        Text(
            me.isAdmin
                ? 'Admins add other admins, HODs and teachers. Every department has its own HOD.'
                : 'Add teachers and manage their logins. Only the admin can add an HOD.',
            style: t(context, Type.subhead, color: P.secondary)),
        if (me.isAdmin)
          Group(header: 'Departments', footer: 'The department you pick here is the one you are viewing and adding people to.', children: [
            for (final d in state.departments)
              Tile(
                title: '${d['name']}',
                trailing: d['id'] == state.deptId ? Badge('Viewing', P.good) : null,
                onTap: () => _department(context, d),
              ),
            Tile(title: 'Add department', leading: Icon(CupertinoIcons.add, color: c(context, P.accent)), onTap: () => _addDepartment(context)),
          ]),
        if (me.isAdmin)
          Group(header: 'Admins', footer: 'Only an admin can add another admin. You cannot delete your own login.', children: [
            for (final f in state.admins)
              Tile(
                leading: Initials(f.initials),
                title: f.fullName,
                subtitle: f.designation.isEmpty ? f.username : '${f.username} · ${f.designation}',
                trailing: f.id == me.id ? Badge('You', P.good) : Badge('Admin', P.bad),
                onTap: canManage(f) ? () => _manage(context, f) : null,
              ),
          ]),
        Group(header: '${state.departmentName} people', footer: 'Passwords are never shown. Reset one if someone forgets it.', children: [
          for (final f in state.faculty)
            Tile(
              leading: Initials(f.initials),
              title: f.fullName,
              subtitle: f.designation.isEmpty ? f.username : '${f.username} · ${f.designation}',
              trailing: Badge(f.isAdmin ? 'Admin' : f.isHod ? 'HOD' : 'Teacher', f.isAdmin ? P.bad : f.isHod ? P.warn : P.accent),
              onTap: canManage(f) ? () => _manage(context, f) : null,
            ),
        ]),
        Button(me.isAdmin ? 'Add admin, HOD or teacher' : 'Add teacher', icon: CupertinoIcons.add, expand: true, onTap: () => _create(context)),
      ],
    );
  }

  Future<void> _addDepartment(BuildContext context) async {
    final state = AppScope.of(context);
    final v = await askText(context, 'Add department', 'Department name');
    if (v == null || v.trim().isEmpty || !context.mounted) return;
    await attempt(context, () => state.addDepartment(v.trim()), 'Department added');
  }

  Future<void> _department(BuildContext context, Map<String, dynamic> d) {
    final state = AppScope.of(context);
    return showSheet<void>(
      context,
      '${d['name']}',
      (sheet) => Column(children: [
        if (d['id'] != state.deptId)
          Button('View this department', expand: true, onTap: () async {
            final ok = await attempt(sheet, () => state.selectDepartment('${d['id']}'));
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
        const SizedBox(height: 10),
        Button('Rename', expand: true, kind: Kind.tinted, onTap: () async {
          final v = await askText(sheet, 'Rename department', 'Department name', initial: '${d['name']}');
          if (v == null || v.trim().isEmpty || !sheet.mounted) return;
          final ok = await attempt(sheet, () => state.renameDepartment('${d['id']}', v.trim()), 'Renamed');
          if (ok && sheet.mounted) Navigator.pop(sheet);
        }),
      ]),
    );
  }

  Future<void> _create(BuildContext context) {
    final state = AppScope.of(context);
    final admin = state.isAdmin;
    final name = TextEditingController(), designation = TextEditingController(), password = TextEditingController();
    var role = 'teacher';
    var dept = state.deptId ?? '';
    String deptName(String id) {
      final m = state.departments.where((d) => d['id'] == id);
      return m.isEmpty ? '' : '${m.first['name']}';
    }

    return showSheet<void>(
      context,
      'New login',
      (sheet) => StatefulBuilder(
        builder: (inner, set) => Column(children: [
          Field('Name', name, hint: 'Prof. Arun Kumar'),
          // The admin chooses any role; an HOD can only add teachers, so that is the only choice.
          Choice<String>('Role', value: role, options: admin ? const ['admin', 'hod', 'teacher'] : const ['teacher'],
              name: (v) => v == 'admin' ? 'Admin' : v == 'hod' ? 'HOD' : 'Teacher', onChanged: (v) => set(() => role = v)),
          if (admin) Field('Designation', designation, hint: 'Assistant Professor'),
          if (admin && role != 'admin')
            Choice<String>('Department', value: dept, options: [for (final d in state.departments) '${d['id']}'], name: deptName,
                onChanged: (v) => set(() => dept = v))
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(admin ? 'Admins work across every department.' : 'Teacher of ${state.departmentName}',
                  style: t(inner, Type.subhead, color: P.secondary)),
            ),
          Field('Password (at least 8 characters)', password, obscure: true),
          Button('Create login', expand: true, onTap: () async {
            if (name.text.trim().isEmpty || password.text.length < 8) {
              toast(sheet, 'Enter a name and a password of at least 8 characters.', error: true);
              return;
            }
            if (admin && role != 'admin' && dept.isEmpty) {
              toast(sheet, 'Choose a department.', error: true);
              return;
            }
            String? username;
            final ok = await attempt(inner, () async {
              username = await state.createMember(
                  name.text.trim(), admin ? designation.text.trim() : '', password.text, role,
                  departmentId: admin ? dept : null);
            });
            if (!ok || !sheet.mounted) return;
            await showCupertinoDialog<void>(
              context: sheet,
              builder: (dialog) => CupertinoAlertDialog(
                title: const Text('Login created'),
                content: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Username: $username\nPassword: ${password.text}\n\nGive both to ${name.text.trim()}. The password is not shown again.'),
                ),
                actions: [CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(dialog), child: const Text('Done'))],
              ),
            );
            if (sheet.mounted) Navigator.pop(sheet);
          }),
        ]),
      ),
    );
  }

  Future<void> _manage(BuildContext context, Profile f) {
    final state = AppScope.of(context);
    final name = TextEditingController(text: f.fullName), designation = TextEditingController(text: f.designation);
    var role = f.role;
    return showSheet<void>(
      context,
      f.fullName,
      (sheet) => StatefulBuilder(
        builder: (inner, set) => Column(children: [
          Field('Full name', name),
          Field('Designation', designation),
          if (state.isAdmin && !f.isAdmin)
            Choice<String>('Permission level', value: role, options: const ['hod', 'teacher'],
                name: (v) => v == 'hod' ? 'HOD' : 'Teacher', onChanged: (v) => set(() => role = v)),
          Button('Save changes', expand: true, onTap: () async {
            if (name.text.trim().isEmpty) return toast(sheet, 'Enter a name.', error: true);
            final ok = await attempt(inner, () => state.updateMember(f, name.text.trim(), designation.text.trim(), role), 'Saved');
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
          const SizedBox(height: 10),
          Button('Reset password', expand: true, kind: Kind.tinted, onTap: () async {
            final p = await askText(sheet, 'New password', 'At least 8 characters');
            if (p == null || !sheet.mounted) return;
            if (p.length < 8) return toast(sheet, 'Use at least 8 characters.', error: true);
            await attempt(sheet, () => state.backend.resetPassword(f.id, p), 'Password reset');
          }),
          const SizedBox(height: 10),
          Button('Delete login', expand: true, kind: Kind.destructive, onTap: () async {
            if (!await confirm(sheet, 'Delete ${f.username}?', f.isAdmin ? 'They can no longer sign in.' : 'They can no longer sign in. Their subjects become available again.', 'Delete')) return;
            if (!sheet.mounted) return;
            final ok = await attempt(sheet, () => state.deleteMember(f), 'Login deleted');
            if (ok && sheet.mounted) Navigator.pop(sheet);
          }),
        ]),
      ),
    );
  }
}
