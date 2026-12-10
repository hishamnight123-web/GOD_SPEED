import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'backend.dart';

/// Talks to Supabase over its REST APIs (Auth, PostgREST, Storage).
/// Access rules are enforced by the policies in supabase/schema.sql.
class SupabaseBackend implements Backend {
  SupabaseBackend(this.url, this.anonKey);
  final String url;
  final String anonKey;

  static const _refreshKey = 'godspeed_refresh_v1';
  static const _bucket = 'course-files';
  static const _domain = 'godspeed.app';

  final _client = http.Client();
  late SharedPreferences _prefs;
  String? _token, _userId;
  DateTime _expires = DateTime(0);
  Future<bool>? _refreshing;

  @override
  bool get isDemo => false;

  @override
  Future<void> init() async => _prefs = await SharedPreferences.getInstance();

  String _email(String username) => '${username.trim().toLowerCase()}@$_domain';

  Map<String, String> _headers([Map<String, String> extra = const {}]) => {
        'apikey': anonKey,
        'Authorization': 'Bearer ${_token ?? anonKey}',
        'Content-Type': 'application/json',
        ...extra,
      };

  Future<http.Response> _send(String method, String path,
      {Object? body, Map<String, String> headers = const {}, bool auth = true}) async {
    if (auth && _token != null && DateTime.now().isAfter(_expires)) await _refresh();
    final req = http.Request(method, Uri.parse('$url$path'))..headers.addAll(_headers(headers));
    if (body is Uint8List) {
      req.bodyBytes = body;
    } else if (body != null) {
      req.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 30)));
    } catch (_) {
      throw AppError('Can\'t reach the server. Check your internet connection.');
    }
    if (res.statusCode >= 400) {
      var msg = 'Request failed (${res.statusCode}).';
      try {
        final j = jsonDecode(res.body) as Map;
        msg = '${j['error_description'] ?? j['msg'] ?? j['message'] ?? j['error'] ?? msg}';
      } catch (_) {}
      throw AppError(msg);
    }
    return res;
  }

  Future<void> _session(Map j) async {
    _token = j['access_token'] as String;
    _userId = (j['user'] as Map)['id'] as String;
    _expires = DateTime.now().add(Duration(seconds: (j['expires_in'] as num).toInt() - 60));
    await _prefs.setString(_refreshKey, j['refresh_token'] as String);
  }

  /// Shared so parallel requests don't spend the same refresh token twice.
  Future<bool> _refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final rt = _prefs.getString(_refreshKey);
    if (rt == null) return false;
    _token = null;
    final res = await _send('POST', '/auth/v1/token?grant_type=refresh_token', body: {'refresh_token': rt}, auth: false);
    await _session(jsonDecode(res.body) as Map);
    return true;
  }

  Future<Profile?> _me() async {
    final rows = await list('profiles', where: {'id': _userId!});
    return rows.isEmpty ? null : Profile(rows.first);
  }

  @override
  Future<List<Json>> colleges() => list('colleges');

  @override
  Future<Profile?> restore() async {
    try {
      return await _refresh() ? await _me() : null;
    } on AppError {
      return null;
    }
  }

  @override
  Future<Profile> signIn(String username, String password, String collegeId) async {
    _token = null;
    final res = await _send('POST', '/auth/v1/token?grant_type=password',
        body: {'email': _email(username), 'password': password}, auth: false);
    await _session(jsonDecode(res.body) as Map);
    final me = await _me();
    if (me == null) {
      await signOut();
      throw AppError('This account has no portal access. Ask your HOD.');
    }
    if (me.collegeId != collegeId) {
      await signOut();
      throw AppError('This account belongs to another institution.');
    }
    return me;
  }

  @override
  Future<void> signOut() async {
    _token = null;
    _userId = null;
    await _prefs.remove(_refreshKey);
  }

  @override
  Future<void> changePassword(String password) async =>
      _send('PUT', '/auth/v1/user', body: {'password': password});

  @override
  Future<List<Json>> list(String table, {Map<String, String> where = const {}}) async {
    final out = <Json>[];
    const page = 1000;
    while (true) {
      final query = {
        'select': '*',
        'order': 'id',
        'limit': '$page',
        'offset': '${out.length}',
        for (final e in where.entries) e.key: 'eq.${e.value}',
      };
      final res = await _send('GET', '/rest/v1/$table?${Uri(queryParameters: query).query}');
      final rows = asList(jsonDecode(utf8.decode(res.bodyBytes)));
      out.addAll(rows);
      if (rows.length < page) return out;
    }
  }

  /// Row level security silently matches nothing, so an empty reply is a denial.
  void _mustAffect(http.Response res) {
    if ((jsonDecode(res.body) as List).isEmpty) throw AppError('You don\'t have permission to change this.');
  }

  static const _returning = {'Prefer': 'return=representation'};

  @override
  Future<void> insert(String table, List<Json> rows) async {
    if (rows.isEmpty) return;
    await _send('POST', '/rest/v1/$table', body: rows, headers: {'Prefer': 'return=minimal'});
  }

  @override
  Future<void> update(String table, String id, Json patch) async =>
      _mustAffect(await _send('PATCH', '/rest/v1/$table?id=eq.$id', body: patch, headers: _returning));

  @override
  Future<void> upsert(String table, Json row) async => _mustAffect(await _send('POST', '/rest/v1/$table',
      body: row, headers: {'Prefer': 'resolution=merge-duplicates,return=representation'}));

  @override
  Future<void> delete(String table, String id) async =>
      _mustAffect(await _send('DELETE', '/rest/v1/$table?id=eq.$id', headers: _returning));

  String _object(String path) => path.split('/').map(Uri.encodeComponent).join('/');

  @override
  Future<void> uploadFile(String path, Uint8List bytes) async => _send('POST', '/storage/v1/object/$_bucket/${_object(path)}',
      body: bytes, headers: {'Content-Type': 'application/octet-stream'});

  @override
  Future<Uint8List> downloadFile(String path) async =>
      (await _send('GET', '/storage/v1/object/authenticated/$_bucket/${_object(path)}')).bodyBytes;

  @override
  Future<void> removeFile(String path) async => _send('DELETE', '/storage/v1/object/$_bucket/${_object(path)}');

  @override
  Future<String?> signedUrl(String path) async {
    final res = await _send('POST', '/storage/v1/object/sign/$_bucket/${_object(path)}', body: {'expiresIn': 300});
    final link = (jsonDecode(res.body) as Map)['signedURL'] as String?;
    if (link == null) throw AppError('Could not open the document.');
    return link.startsWith('http') ? link : '$url/storage/v1${link.startsWith('/') ? '' : '/'}$link';
  }

  @override
  Future<void> createMember(
      {required String username,
      required String password,
      required String fullName,
      required String designation,
      required String role,
      required String? departmentId}) async {
    // Sign up with the public key so the signed-in user's own session is untouched.
    final res = await http.post(Uri.parse('$url/auth/v1/signup'),
        headers: {'apikey': anonKey, 'Content-Type': 'application/json'},
        body: jsonEncode({'email': _email(username), 'password': password}));
    final j = jsonDecode(res.body) as Map;
    if (res.statusCode >= 400) throw AppError('${j['msg'] ?? j['message'] ?? 'Could not create the login.'}');
    final id = ((j['user'] ?? j) as Map)['id'] as String?;
    if (id == null) throw AppError('Could not create the login.');
    await _send('POST', '/rest/v1/rpc/add_member', body: {
      'new_id': id, 'new_username': username, 'new_name': fullName, 'new_designation': designation,
      'new_role': role, 'new_department': departmentId,
    });
  }

  @override
  Future<void> updateMember(String id, {required String fullName, required String designation, required String role}) async =>
      _send('POST', '/rest/v1/rpc/update_member',
          body: {'target': id, 'new_name': fullName, 'new_designation': designation, 'new_role': role});

  @override
  Future<void> deleteMember(String id) async => _send('POST', '/rest/v1/rpc/remove_member', body: {'target': id});

  @override
  Future<void> resetPassword(String id, String password) async =>
      _send('POST', '/rest/v1/rpc/reset_member_password', body: {'target': id, 'new_password': password});
}
