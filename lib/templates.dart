/// Default course file indexes. Theory follows the demo portal; practical follows
/// the "COURSE FILE - INDEX (PRACTICAL)" sheet.
///
/// [uploader] says who may attach documents: the head of department ('hod') or the
/// teacher who teaches the subject ('teacher'). [kind] 'outcomes' opens the course
/// outcomes page instead of a plain file list.
class ItemTemplate {
  const ItemTemplate(this.title, this.uploader, [this.kind = '']);
  final String title;
  final String uploader;
  final String kind;
}

const _hod = 'hod', _teacher = 'teacher';

const theoryItems = [
  ItemTemplate('Vision and mission of the department', _hod),
  ItemTemplate('PEOs, POs and PSOs of the program', _hod),
  ItemTemplate('Time table', _hod),
  ItemTemplate('Scheme and syllabus', _teacher),
  ItemTemplate('CO statements, mapping with POs and PSOs, justification', _hod, 'outcomes'),
  ItemTemplate('Lecture schedule', _teacher),
  ItemTemplate('Lecture execution', _teacher),
  ItemTemplate('Lecture notes', _teacher),
  ItemTemplate('Series test question papers', _teacher),
  ItemTemplate('Series test answer keys', _teacher),
  ItemTemplate('Series test sample answer sheets', _teacher),
  ItemTemplate('Series test CO evaluation sheets', _teacher),
  ItemTemplate('Assignment questions', _teacher),
  ItemTemplate('Assignment answer keys', _teacher),
  ItemTemplate('Sample assignment sheets', _teacher),
  ItemTemplate('Assignment CO evaluation sheets', _teacher),
  ItemTemplate('Board exam - previous question papers*', _teacher),
  ItemTemplate('Board exam - previous answer keys*', _teacher),
  ItemTemplate('Attendance', _teacher),
  ItemTemplate('Continuous evaluation marks – Tests, Assignments', _teacher),
  ItemTemplate('Generated (tekerala) continuous evaluation details', _teacher),
  ItemTemplate('Generated (tekerala) internal assessment details', _teacher),
];

const labItems = [
  ItemTemplate('Vision and Mission of the Department', _hod),
  ItemTemplate('POs, PSOs and PEOs of the program', _hod),
  ItemTemplate('Time Table', _hod),
  ItemTemplate('Name List of Students', _teacher),
  ItemTemplate('Syllabus', _teacher),
  ItemTemplate('CO-PO/PSO Mapping with Justification', _hod, 'outcomes'),
  ItemTemplate('Name of Experiments', _teacher),
  ItemTemplate('Course Diary', _teacher),
  ItemTemplate('Internal Test question papers', _teacher),
  ItemTemplate('Internal Test sample answer sheets', _teacher),
  ItemTemplate('Internal Test CO evaluation sheets', _teacher),
  ItemTemplate('Continuous Evaluation Report', _teacher),
  ItemTemplate('Internal Assessment Details', _teacher),
  ItemTemplate('CO Attainment Sheet', _teacher),
  ItemTemplate('PO/PSO Attainment Sheet', _teacher),
];
