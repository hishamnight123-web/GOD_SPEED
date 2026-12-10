import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../templates.dart';
import '../timetable.dart';
import 'backend.dart';

/// Offline demo backend: everything is stored on this device only.
class LocalBackend implements Backend {
  static const _dbKey = 'godspeed_db_v3';
  static const _userKey = 'godspeed_user_v2';
  static const _maxFile = 1500 * 1024;

  late SharedPreferences _prefs;
  late Map<String, List<Json>> _db;

  @override
  bool get isDemo => true;

  @override
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString(_dbKey);
    if (raw == null) {
      _db = _seed();
      await _save();
    } else {
      _db = (jsonDecode(raw) as Map).map((k, v) => MapEntry('$k', asList(v)));
    }
  }

  Future<void> _save() async {
    final ok = await _prefs.setString(_dbKey, jsonEncode(_db));
    if (!ok) throw AppError('Device storage is full.');
  }

  List<Json> _t(String table) => _db.putIfAbsent(table, () => []);

  Json _copy(Json j) => Json.from(jsonDecode(jsonEncode(j)) as Map);

  @override
  Future<List<Json>> colleges() async => _t('colleges').map(_copy).toList();

  @override
  Future<Profile?> restore() async {
    final id = _prefs.getString(_userKey);
    final p = _t('profiles').where((e) => e['id'] == id);
    return p.isEmpty ? null : Profile(_copy(p.first));
  }

  @override
  Future<Profile> signIn(String username, String password, String collegeId) async {
    final u = username.trim().toLowerCase();
    final match = _t('profiles').where((e) => e['username'] == u && e['password'] == password);
    if (match.isEmpty) throw AppError('Username or password is incorrect.');
    if (match.first['college_id'] != collegeId) throw AppError('This account belongs to another institution.');
    await _prefs.setString(_userKey, match.first['id'] as String);
    return Profile(_copy(match.first));
  }

  @override
  Future<void> signOut() async => _prefs.remove(_userKey);

  @override
  Future<void> changePassword(String password) async =>
      resetPassword(_prefs.getString(_userKey) ?? '', password);

  @override
  Future<List<Json>> list(String table, {Map<String, String> where = const {}}) async => [
        for (final row in _t(table))
          if (where.entries.every((e) => '${row[e.key]}' == e.value)) _copy(row)..remove('password'),
      ];

  @override
  Future<void> insert(String table, List<Json> rows) async {
    _t(table).addAll(rows.map(_copy));
    await _save();
  }

  @override
  Future<void> update(String table, String id, Json patch) async {
    final row = _t(table).firstWhere((e) => e['id'] == id, orElse: () => throw AppError('That item no longer exists.'));
    row.addAll(_copy(patch));
    await _save();
  }

  @override
  Future<void> upsert(String table, Json row) async {
    _t(table).removeWhere((e) => e['id'] == row['id']);
    _t(table).add(_copy(row));
    await _save();
  }

  @override
  Future<void> delete(String table, String id) async {
    _t(table).removeWhere((e) => e['id'] == id);
    if (table == 'subjects') {
      for (final t in ['course_items', 'outcomes', 'attainment', 'item_files']) {
        _t(t).removeWhere((e) => e['subject_id'] == id || e['id'] == id);
      }
    }
    if (table == 'course_items') _t('item_files').removeWhere((e) => e['item_id'] == id);
    await _save();
  }

  @override
  Future<void> uploadFile(String path, Uint8List bytes) async {
    if (bytes.length > _maxFile) {
      throw AppError('Demo mode stores files up to 1.5 MB. Connect Supabase for larger files.');
    }
    if (!await _prefs.setString('file:$path', base64Encode(bytes))) {
      throw AppError('Device storage is full.');
    }
  }

  @override
  Future<Uint8List> downloadFile(String path) async {
    final s = _prefs.getString('file:$path');
    if (s == null) throw AppError('The file is not on this device.');
    return base64Decode(s);
  }

  @override
  Future<void> removeFile(String path) async => _prefs.remove('file:$path');

  @override
  Future<String?> signedUrl(String path) async => null;

  @override
  Future<void> createMember(
      {required String username,
      required String password,
      required String fullName,
      required String designation,
      required String role,
      required String? departmentId}) async {
    if (_t('profiles').any((e) => e['username'] == username)) {
      throw AppError('Username "$username" already exists.');
    }
    final college = role == 'admin'
        ? _t('colleges').first['id']
        : _t('departments').firstWhere((d) => d['id'] == departmentId)['college_id'];
    await insert('profiles', [
      {
        'id': newId(),
        'college_id': college,
        'department_id': role == 'admin' ? null : departmentId,
        'username': username,
        'password': password,
        'role': role,
        'full_name': fullName,
        'designation': designation,
      }
    ]);
  }

  @override
  Future<void> updateMember(String id, {required String fullName, required String designation, required String role}) =>
      update('profiles', id, {'full_name': fullName, 'designation': designation, 'role': role});

  @override
  Future<void> deleteMember(String id) async {
    for (final s in _t('subjects')) {
      if (s['teacher_id'] == id) s['teacher_id'] = null;
    }
    await delete('profiles', id);
  }

  @override
  Future<void> resetPassword(String id, String password) => update('profiles', id, {'password': password});

  Map<String, List<Json>> _seed() {
    final college = newId(), admin = newId();
    final dept = newId(), dept2 = newId();
    final hod = newId(), teacher = newId();
    final y25 = newId(), y26 = newId(), y26b = newId();
    final subjects = <Json>[], items = <Json>[], outcomes = <Json>[];

    String subject(String d, String year, String code, String name, int sem, String? teacherId, {bool lab = false}) {
      final id = newId();
      subjects.add({
        'id': id, 'department_id': d, 'year_id': year, 'code': code, 'name': name, 'semester': sem,
        'credits': 4, 'type': lab ? 'lab' : 'theory', 'teacher_id': teacherId,
      });
      final template = lab ? labItems : theoryItems;
      for (var i = 0; i < template.length; i++) {
        items.add({
          'id': newId(), 'department_id': d, 'subject_id': id, 'position': i, 'title': template[i].title,
          'uploader': template[i].uploader, 'kind': template[i].kind,
        });
      }
      return id;
    }

    void co(String d, String sid, String code, String title, String desc, String bloom, Json po) => outcomes.add({
          'id': newId(), 'department_id': d, 'subject_id': sid, 'code': code,
          'title': title, 'description': desc, 'bloom': bloom, 'po': po, 'justification': '',
        });

    subject(dept, y25, 'CS201', 'Data Structures', 2, teacher);
    final cn = subject(dept, y26, 'CS301', 'Computer Networks & Topologies', 3, teacher);
    subject(dept, y26, 'BCA-502', 'Distributed Systems', 5, null);
    final oop = subject(dept, y26, '4131', 'Object Oriented Programming', 4, teacher);

    co(dept, cn, 'CO1', 'Network Reference Models',
        'Understand fundamental concepts of computer networking, OSI/TCP-IP reference models.', 'Understand', {});
    co(dept, cn, 'CO2', 'Routing Algorithms & IP Addressing',
        'Explain different networking protocols, routing algorithms, and hierarchical IP addressing.', 'Understand', {});
    co(dept, cn, 'CO3', 'Transport Layer & Error Control',
        'Analyze network architectures, transport layer flow control, and error recovery mechanisms.', 'Analyze', {});
    for (var i = 1; i <= 4; i++) {
      co(dept, oop, 'CO$i', 'Course outcome $i', 'Add the official CO statement from the syllabus.', 'Apply', {'PO1': 3});
    }

    // Fictional students. Import real mark lists from Excel; never commit them.
    final students = [
      for (var i = 1; i <= 12; i++)
        {'roll': '$i', 'name': 'Student ${i.toString().padLeft(2, '0')}', 'marks': [9 + i % 11, 8 + (i * 3) % 12, 12 + i % 9, 10 + (i * 5) % 11]}
    ];
    const g = ['A', 'B', 'C', 'D', 'B', 'C', 'A', 'D', 'F', 'C', 'B', 'S'];

    return {
      'colleges': [
        {'id': college, 'name': 'Government Polytechnic College, Palakkad'}
      ],
      'departments': [
        {'id': dept, 'college_id': college, 'name': 'Computer Hardware Engineering'},
        {'id': dept2, 'college_id': college, 'name': 'Electronics Engineering'},
      ],
      'academic_years': [
        {'id': y25, 'department_id': dept, 'name': '2025-26'},
        {'id': y26, 'department_id': dept, 'name': '2026-27'},
        {'id': y26b, 'department_id': dept2, 'name': '2026-27'},
      ],
      'profiles': [
        {
          'id': admin, 'college_id': college, 'department_id': null, 'username': 'admin', 'password': 'admin123',
          'role': 'admin', 'full_name': 'College Admin', 'designation': 'Administrator',
        },
        {
          'id': hod, 'college_id': college, 'department_id': dept, 'username': 'hod', 'password': 'hod123', 'role': 'hod',
          'full_name': 'Dr. Astrid Lindholm', 'designation': 'Head of Department',
        },
        {
          'id': teacher, 'college_id': college, 'department_id': dept, 'username': 'teacher', 'password': 'teacher@123',
          'role': 'teacher', 'full_name': 'Prof. Meera Nair', 'designation': 'Lecturer',
        },
      ],
      'subjects': subjects,
      'course_items': items,
      'item_files': <Json>[],
      'outcomes': outcomes,
      'timetables': [
        {
          'id': y26, 'department_id': dept, 'year_id': y26,
          'data': demoTimetable(
                  college: 'Government Polytechnic College, Palakkad',
                  department: 'Computer Hardware Engineering / Computer Science and Technology',
                  year: '2026-2027')
              .toJson(),
        }
      ],
      'attainment': [
        {
          'id': oop, 'department_id': dept, 'subject_id': oop,
          'data': {
            'internal': students,
            'board': [
              for (var i = 1; i <= 12; i++)
                {'roll': '$i', 'reg': 'DEMO${1000 + i}', 'name': 'Student ${i.toString().padLeft(2, '0')}', 'appearance': 'P', 'grade': g[i - 1]}
            ],
          },
        }
      ],
    };
  }
}
