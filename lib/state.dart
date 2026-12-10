
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'attainment.dart';
import 'backend/backend.dart';
import 'models.dart';
import 'templates.dart';
import 'timetable.dart';

class AppState extends ChangeNotifier {
  AppState(this.backend);
  final Backend backend;

  Profile? user;
  bool booting = true;
  String? bootError;

  List<Json> departments = [];

  /// The department being worked on. Fixed for everyone except the admin.
  String? deptId;
  Json department = {};
  String collegeName = '';
  List<AcademicYear> years = [];
  String? yearId;
  List<Profile> faculty = [];

  /// Every admin of the college. Loaded for admins only.
  List<Profile> admins = [];

  /// Every subject of this department and year.
  List<Subject> catalogue = [];

  /// The subjects this user may open: all for admin and HOD, own for a teacher.
  List<Subject> subjects = [];
  List<CourseItem> items = [];

  /// Items 1-3 of every subject in the department (read-only for teachers).
  List<CourseItem> sharedItems = [];
  List<ItemFile> files = [];
  List<Outcome> outcomes = [];
  Timetable? timetable;
  Map<String, AttainmentData> attainment = {};

  bool get isAdmin => user?.isAdmin ?? false;
  bool get isHod => user?.isHod ?? false;
  bool get isHead => user?.isHead ?? false;

  String get departmentName => '${department['name'] ?? ''}';
  String get yearName {
    final m = years.where((y) => y.id == yearId);
    return m.isEmpty ? '' : m.first.name;
  }

  String get term => yearName;

  String _need() => deptId ?? (throw AppError('Choose a department first.'));
  String _year() => yearId ?? (throw AppError('Create an academic year first.'));

  Future<void> boot() async {
    try {
      await backend.init();
      user = await backend.restore();
      if (user != null) await reload();
    } catch (e) {
      bootError = '$e';
      user = null;
    }
    booting = false;
    notifyListeners();
  }

  Future<void> signIn(String username, String password, String collegeId) async {
    user = await backend.signIn(username, password, collegeId);
    deptId = null;
    yearId = null;
    try {
      await reload();
    } catch (_) {
      user = null;
      rethrow;
    }
  }

  Future<void> signOut() async {
    await backend.signOut();
    user = null;
    deptId = null;
    yearId = null;
    departments = [];
    department = {};
    years = [];
    faculty = [];
    admins = [];
    catalogue = [];
    subjects = [];
    items = [];
    sharedItems = [];
    files = [];
    outcomes = [];
    timetable = null;
    attainment = {};
    notifyListeners();
  }

  Future<void> reload() async {
    final me = user!;
    final lists = await Future.wait([backend.list('departments'), backend.list('colleges')]);
    departments = lists[0]..sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    final college = lists[1].where((c) => c['id'] == me.collegeId);
    collegeName = college.isEmpty ? '' : '${college.first['name']}';
    admins = me.isAdmin ? (await backend.list('profiles', where: {'role': 'admin'})).map(Profile.new).toList() : [];

    if (me.isAdmin) {
      if (!departments.any((d) => d['id'] == deptId)) {
        deptId = departments.isEmpty ? null : '${departments.first['id']}';
      }
    } else {
      deptId = me.departmentId;
    }

    final here = departments.where((d) => d['id'] == deptId);
    if (deptId == null || here.isEmpty) {
      department = {};
      years = [];
      yearId = null;
      faculty = [];
      catalogue = [];
      subjects = [];
      items = [];
      sharedItems = [];
      files = [];
      outcomes = [];
      timetable = null;
      attainment = {};
      notifyListeners();
      return;
    }
    department = here.first;

    final w = {'department_id': deptId!};
    years = (await backend.list('academic_years', where: w)).map(AcademicYear.new).toList()
      ..sort((a, b) => b.name.compareTo(a.name));
    if (!years.any((y) => y.id == yearId)) yearId = years.isEmpty ? null : years.first.id;

    final yw = {...w, if (yearId != null) 'year_id': yearId!};
    final empty = Future.value(<Json>[]);
    final r = await Future.wait([
      backend.list('profiles', where: w),
      yearId == null ? empty : backend.list('subjects', where: yw),
      backend.list('course_items', where: w),
      backend.list('item_files', where: w),
      backend.list('outcomes', where: w),
      yearId == null ? empty : backend.list('timetables', where: yw),
      backend.list('attainment', where: w),
    ]);
    faculty = r[0].map(Profile.new).toList()
      ..sort((a, b) => a.isHod == b.isHod ? a.fullName.compareTo(b.fullName) : (a.isHod ? -1 : 1));
    catalogue = r[1].map(Subject.new).toList()..sort((a, b) => a.code.compareTo(b.code));
    subjects = catalogue.where((s) => isHead || s.teacherId == me.id).toList();
    final visible = {for (final s in subjects) s.id};
    // Items 1-3 (HOD uploads, no outcomes) are shared: every teacher of the department can read them.
    final all = r[2].map(CourseItem.new).toList();
    final sharedIds = {for (final i in all) if (i.isShared) i.id};
    items = all.where((i) => visible.contains(i.subjectId)).toList()..sort((a, b) => a.position.compareTo(b.position));
    sharedItems = all.where((i) => i.isShared).toList();
    files = r[3].map(ItemFile.new).where((f) => visible.contains(f.subjectId) || sharedIds.contains(f.itemId)).toList()
      ..sort((a, b) => '${a.data['created_at']}'.compareTo('${b.data['created_at']}'));
    outcomes = r[4].map(Outcome.new).where((o) => visible.contains(o.subjectId)).toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    timetable = r[5].isEmpty ? null : Timetable.fromJson(Json.from((r[5].first['data'] ?? {}) as Map));
    attainment = {
      for (final a in r[6])
        if (visible.contains('${a['subject_id']}')) '${a['subject_id']}': AttainmentData.fromJson(Json.from((a['data'] ?? {}) as Map)),
    };
    notifyListeners();
  }

  Future<void> _then(Future<void> work) async {
    await work;
    await reload();
  }

  String teacherName(String? id) {
    final m = faculty.where((f) => f.id == id);
    return m.isEmpty ? 'Unassigned' : m.first.fullName;
  }

  Subject? subject(String id) {
    final m = catalogue.where((s) => s.id == id);
    return m.isEmpty ? null : m.first;
  }

  List<CourseItem> itemsOf(String sid) => items.where((i) => i.subjectId == sid).toList();
  /// Documents attached to this very item.
  List<ItemFile> ownFilesOf(String itemId) => files.where((f) => f.itemId == itemId).toList();

  /// Documents of an item. A shared item shows the documents of every subject's copy of it,
  /// so the HOD uploads once and all teachers of the department see it.
  List<ItemFile> filesOf(String itemId) {
    final match = sharedItems.where((i) => i.id == itemId);
    if (match.isEmpty) return ownFilesOf(itemId);
    final key = match.first.title.trim().toLowerCase();
    final ids = {for (final i in sharedItems) if (i.title.trim().toLowerCase() == key) i.id};
    return files.where((f) => ids.contains(f.itemId)).toList();
  }

  List<Outcome> outcomesOf(String sid) => outcomes.where((o) => o.subjectId == sid).toList();
  /// Only the subject's own teacher edits marks, results and targets; the HOD and admin view and export.
  bool canEditAttainment(String sid) => user != null && subject(sid)?.teacherId == user!.id;
  AttainmentData attainmentOf(String sid) => attainment[sid] ?? AttainmentData();
  bool hasFiles(CourseItem i) => filesOf(i.id).isNotEmpty;
  int get itemsWithFiles => items.where(hasFiles).length;
  List<Subject> get available => catalogue.where((s) => s.teacherId == null).toList();

  /// Items 1-3 and the outcomes page belong to the HOD; the rest to the subject's teacher.
  bool canWrite(CourseItem i) {
    if (user == null) return false;
    if (i.hodOnly) return isHead;
    return subject(i.subjectId)?.teacherId == user!.id;
  }

  // Years and departments

  Future<void> selectYear(String id) async {
    yearId = id;
    await reload();
  }

  Future<void> selectDepartment(String id) async {
    deptId = id;
    yearId = null;
    await reload();
  }

  /// A new year can carry over the subject list, course file index and outcomes.
  Future<void> createYear(String name, {required bool copy}) async {
    final dept = _need();
    if (years.any((y) => y.name.toLowerCase() == name.toLowerCase())) throw AppError('$name already exists.');
    final id = newId();
    await backend.insert('academic_years', [
      {'id': id, 'department_id': dept, 'name': name}
    ]);
    if (copy) {
      final subjectRows = <Json>[], itemRows = <Json>[], outcomeRows = <Json>[];
      for (final s in catalogue) {
        final sid = newId();
        subjectRows.add({
          'id': sid, 'department_id': dept, 'year_id': id, 'code': s.code, 'name': s.name,
          'semester': s.semester, 'credits': s.credits, 'type': s.isLab ? 'lab' : 'theory', 'teacher_id': null,
        });
        for (final i in itemsOf(s.id)) {
          itemRows.add({
            'id': newId(), 'department_id': dept, 'subject_id': sid, 'position': i.position, 'title': i.title,
            'uploader': i.uploader, 'kind': i.data['kind'] ?? '',
          });
        }
        for (final o in outcomesOf(s.id)) {
          outcomeRows.add({
            'id': newId(), 'department_id': dept, 'subject_id': sid, 'code': o.code, 'title': o.title,
            'description': o.description, 'bloom': o.bloom, 'po': o.po, 'justification': o.justification,
          });
        }
      }
      await backend.insert('subjects', subjectRows);
      await backend.insert('course_items', itemRows);
      await backend.insert('outcomes', outcomeRows);
    }
    yearId = id;
    await reload();
  }

  Future<void> addDepartment(String name) async {
    final id = newId();
    await backend.insert('departments', [
      {'id': id, 'college_id': user!.collegeId, 'name': name}
    ]);
    deptId = id;
    yearId = null;
    await reload();
  }

  Future<void> renameDepartment(String id, String name) => _then(backend.update('departments', id, {'name': name}));

  // Subjects

  Future<void> saveSubject(Subject? existing, Json values) async {
    if (existing != null) return _then(backend.update('subjects', existing.id, values));
    final id = newId();
    final dept = _need();
    await backend.insert('subjects', [
      {...values, 'id': id, 'department_id': dept, 'year_id': _year()}
    ]);
    final template = values['type'] == 'lab' ? labItems : theoryItems;
    await _then(backend.insert('course_items', [
      for (var i = 0; i < template.length; i++)
        {
          'id': newId(), 'department_id': dept, 'subject_id': id, 'position': i, 'title': template[i].title,
          'uploader': template[i].uploader, 'kind': template[i].kind,
        }
    ]));
  }

  /// A teacher (or the HOD) takes a subject the HOD created.
  Future<void> claim(Subject s) => _then(backend.update('subjects', s.id, {'teacher_id': user!.id}));
  Future<void> release(Subject s) => _then(backend.update('subjects', s.id, {'teacher_id': null}));

  Future<void> deleteSubject(Subject s) async {
    for (final f in files.where((f) => f.subjectId == s.id)) {
      await _dropFile(f.path);
    }
    await _then(backend.delete('subjects', s.id));
  }

  // Course file

  Future<void> addItem(String subjectId, String title, String uploader) {
    final list = itemsOf(subjectId);
    return _then(backend.insert('course_items', [
      {
        'id': newId(), 'department_id': _need(), 'subject_id': subjectId,
        'position': list.isEmpty ? 0 : list.last.position + 1, 'title': title, 'uploader': uploader, 'kind': '',
      }
    ]));
  }

  Future<void> editItem(CourseItem i, String title, String uploader) =>
      _then(backend.update('course_items', i.id, {'title': title, 'uploader': uploader}));

  Future<void> deleteItem(CourseItem i) async {
    for (final f in ownFilesOf(i.id)) {
      await _dropFile(f.path);
    }
    await _then(backend.delete('course_items', i.id));
  }

  Future<void> _dropFile(String? path) async {
    if (path == null) return;
    try {
      await backend.removeFile(path);
    } on AppError {
      // A leftover file is harmless; the row is what people see.
    }
  }

  /// Attaches documents to an item. Returns how many were saved.
  Future<int> addFiles(CourseItem item, List<(String, Uint8List)> picked) async {
    var saved = 0;
    try {
      for (final (name, bytes) in picked) {
        if (bytes.length > 20 * 1024 * 1024) throw AppError('$name is larger than 20 MB.');
        final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
        final path = '${_need()}/${item.subjectId}/${item.id}/${DateTime.now().microsecondsSinceEpoch}_$safe';
        await backend.uploadFile(path, bytes);
        try {
          await backend.insert('item_files', [
            {
              'id': newId(), 'department_id': _need(), 'subject_id': item.subjectId, 'item_id': item.id,
              'name': name, 'path': path, 'size': bytes.length, 'uploaded_by': user!.id,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            }
          ]);
        } catch (_) {
          await _dropFile(path);
          rethrow;
        }
        saved++;
      }
    } finally {
      if (saved > 0) await reload();
    }
    return saved;
  }

  Future<void> renameFile(ItemFile f, String name) => _then(backend.update('item_files', f.id, {'name': name}));

  Future<void> deleteFile(ItemFile f) async {
    await backend.delete('item_files', f.id);
    await _dropFile(f.path);
    await reload();
  }

  // Outcomes

  Future<void> saveOutcome(Outcome? existing, String subjectId, Json values) => _then(existing != null
      ? backend.update('outcomes', existing.id, values)
      : backend.insert('outcomes', [
          {...values, 'id': newId(), 'department_id': _need(), 'subject_id': subjectId}
        ]));

  Future<void> deleteOutcome(Outcome o) => _then(backend.delete('outcomes', o.id));

  Future<void> importOutcomes(String subjectId, List<Json> rows) async {
    for (final row in rows) {
      final match = outcomesOf(subjectId).where((o) => o.code == row['code']);
      if (match.isEmpty) {
        await backend.insert('outcomes', [
          {'po': {}, ...row, 'id': newId(), 'department_id': _need(), 'subject_id': subjectId}
        ]);
      } else {
        await backend.update('outcomes', match.first.id, row);
      }
    }
    await reload();
  }

  // Attainment

  Future<void> saveAttainment(String subjectId, AttainmentData data) => _then(backend.upsert('attainment',
      {'id': subjectId, 'subject_id': subjectId, 'department_id': _need(), 'data': data.toJson()}));

  // Timetable

  /// Saves the whole timetable of this academic year (replacing any earlier one).
  Future<void> saveTimetable(Timetable t) => _then(backend.upsert('timetables',
      {'id': _year(), 'department_id': _need(), 'year_id': _year(), 'data': t.toJson()}));

  /// Edits the text of one block of the grid.
  Future<void> setTimetableText(int row, int col, String text) {
    final t = timetable;
    if (t == null) throw AppError('Upload the timetable first.');
    return saveTimetable(t.withText(row, col, text));
  }

  // Faculty

  /// Creates a login. The username is made from the name (arun.kumar, then arun.kumar2 if taken)
  /// and returned so it can be handed to the person together with the password.
  Future<String> createMember(String name, String designation, String password, String role, {String? departmentId}) async {
    if (role == 'admin' && !isAdmin) throw AppError('Only an admin can add another admin.');
    final base = usernameFrom(name);
    for (var n = 0; n < 8; n++) {
      final username = n == 0 ? base : '$base${n + 1}';
      try {
        await _then(backend.createMember(
            username: username, password: password, fullName: name, designation: designation, role: role,
            departmentId: role == 'admin' ? null : (departmentId ?? _need())));
        return username;
      } on AppError catch (e) {
        if (!RegExp(r'already|exists|registered', caseSensitive: false).hasMatch(e.message)) rethrow;
      }
    }
    throw AppError('Could not make a free username from that name. Add a surname or initial and try again.');
  }

  /// "Prof. Arun Kumar" -> "arun.kumar".
  static String usernameFrom(String name) {
    final words = name
        .toLowerCase()
        .replaceAll(RegExp(r'\b(prof|dr|mr|mrs|ms|sri|smt)\b\.?'), ' ')
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.isNotEmpty);
    var u = words.join('.');
    if (u.length > 24) u = u.substring(0, 24);
    return u.length < 3 ? '${u}user' : u;
  }

  Future<void> updateMember(Profile p, String name, String designation, String role) =>
      _then(backend.updateMember(p.id, fullName: name, designation: designation, role: role));

  Future<void> deleteMember(Profile p) => _then(backend.deleteMember(p.id));
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
