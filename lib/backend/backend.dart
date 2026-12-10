import 'dart:typed_data';

import '../models.dart';

class AppError implements Exception {
  AppError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Tables: colleges, departments, academic_years, profiles, subjects, course_items,
/// item_files, outcomes, timetables, attainment.
abstract class Backend {
  /// True when data lives only on this device.
  bool get isDemo;

  Future<void> init();
  Future<List<Json>> colleges();
  Future<Profile?> restore();
  Future<Profile> signIn(String username, String password, String collegeId);
  Future<void> signOut();
  Future<void> changePassword(String password);

  Future<List<Json>> list(String table, {Map<String, String> where = const {}});
  Future<void> insert(String table, List<Json> rows);
  Future<void> update(String table, String id, Json patch);
  Future<void> upsert(String table, Json row);
  Future<void> delete(String table, String id);

  Future<void> uploadFile(String path, Uint8List bytes);
  Future<Uint8List> downloadFile(String path);
  Future<void> removeFile(String path);

  /// A short-lived link that opens the file in a browser, or null when the file lives only on this device.
  Future<String?> signedUrl(String path);

  /// Creates a login. Who may create which role is enforced by the database.
  Future<void> createMember(
      {required String username,
      required String password,
      required String fullName,
      required String designation,
      required String role,
      required String? departmentId});
  Future<void> updateMember(String id, {required String fullName, required String designation, required String role});
  Future<void> deleteMember(String id);
  Future<void> resetPassword(String id, String password);
}
