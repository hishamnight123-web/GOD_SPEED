import 'dart:math';

typedef Json = Map<String, dynamic>;

final _rng = Random.secure();

/// RFC 4122 version 4 UUID, so offline and server rows share one id format.
String newId() {
  final b = List<int>.generate(16, (_) => _rng.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

num? asNum(Object? v) => v is num ? v : num.tryParse('${v ?? ''}'.trim());
List<Json> asList(Object? v) => [for (final e in (v as List? ?? const [])) Json.from(e as Map)];

class Profile {
  Profile(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get collegeId => data['college_id'] as String;

  /// Null for an admin, who belongs to the whole institution.
  String? get departmentId => data['department_id'] as String?;
  String get username => data['username'] as String;
  String get fullName => data['full_name'] as String;
  String get designation => (data['designation'] ?? '') as String;
  String get role => '${data['role']}';
  bool get isAdmin => role == 'admin';
  bool get isHod => role == 'hod';

  /// Admin or head of department.
  bool get isHead => isAdmin || isHod;
  String get roleLabel => isAdmin ? 'Admin' : isHod ? 'Head of Department' : 'Teacher';
  String get initials {
    final words = fullName
        .replaceAll(RegExp(r'\b(Dr|Prof|Mr|Mrs|Ms)\.?\s', caseSensitive: false), '')
        .split(RegExp(r'[\s,]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    return words.take(2).map((w) => w.substring(0, 1)).join().toUpperCase();
  }
}

class AcademicYear {
  AcademicYear(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get name => data['name'] as String;
}

class Subject {
  Subject(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get code => data['code'] as String;
  String get name => data['name'] as String;
  int get semester => asNum(data['semester'])?.toInt() ?? 1;
  int get credits => asNum(data['credits'])?.toInt() ?? 4;
  bool get isLab => data['type'] == 'lab';
  String? get teacherId => data['teacher_id'] as String?;
  String get meta => '${isLab ? 'Practical' : 'Core Theory'} • Semester $semester • $credits Credits';
}

/// One line of the course file index. Documents hang off it as [ItemFile]s.
class CourseItem {
  CourseItem(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get subjectId => data['subject_id'] as String;
  int get position => asNum(data['position'])?.toInt() ?? 0;
  String get title => data['title'] as String;

  /// 'hod' or 'teacher': who may attach documents.
  String get uploader => (data['uploader'] ?? 'teacher') as String;
  bool get hodOnly => uploader == 'hod';
  bool get isOutcomes => data['kind'] == 'outcomes';

  /// Department-wide HOD item (course file items 1-3): readable by every teacher of the department.
  bool get isShared => hodOnly && !isOutcomes;
}

class ItemFile {
  ItemFile(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get itemId => data['item_id'] as String;
  String get subjectId => data['subject_id'] as String;
  String get name => data['name'] as String;
  String get path => data['path'] as String;
  int get size => asNum(data['size'])?.toInt() ?? 0;
  String get uploadedBy => (data['uploaded_by'] ?? '') as String;
  DateTime? get created => DateTime.tryParse('${data['created_at']}')?.toLocal();
  String get sizeLabel => size < 1024
      ? '$size B'
      : size < 1024 * 1024
          ? '${(size / 1024).toStringAsFixed(0)} KB'
          : '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  bool get isImage => RegExp(r'\.(png|jpe?g|gif|webp)$', caseSensitive: false).hasMatch(name);
}

const poKeys = ['PO1', 'PO2', 'PO3', 'PO4', 'PO5', 'PO6', 'PO7', 'PSO1', 'PSO2', 'PSO3'];
const bloomLevels = ['Remember', 'Understand', 'Apply', 'Analyze', 'Evaluate', 'Create'];

class Outcome {
  Outcome(this.data);
  final Json data;
  String get id => data['id'] as String;
  String get subjectId => data['subject_id'] as String;
  String get code => data['code'] as String;
  String get title => (data['title'] ?? '') as String;
  String get description => (data['description'] ?? '') as String;
  String get bloom => (data['bloom'] ?? '') as String;
  String get justification => (data['justification'] ?? '') as String;
  Map<String, int> get po => {
        for (final e in ((data['po'] ?? const {}) as Map).entries)
          if (asNum(e.value) != null) '${e.key}': asNum(e.value)!.toInt(),
      };
}
