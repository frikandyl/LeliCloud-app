import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int status;
  final String message;
  final String? code;
  ApiException(this.status, this.message, [this.code]);
  @override
  String toString() => message;
}

/// Praat met de LeliCloud-server (dezelfde /api/v1 als de website).
class Api {
  final String baseUrl;
  String? token;
  Api(String base, [this.token]) : baseUrl = base.trim().replaceAll(RegExp(r'/+$'), '');

  Map<String, String> get authHeaders => token == null ? {} : {'Authorization': 'Bearer $token'};

  Uri _u(String path, [Map<String, String>? q]) {
    final uri = Uri.parse('$baseUrl/api/v1$path');
    return (q == null || q.isEmpty) ? uri : uri.replace(queryParameters: q);
  }

  String thumbUrl(int id, [String size = 's']) => '$baseUrl/api/v1/assets/$id/thumb?size=$size';
  String originalUrl(int id) => '$baseUrl/api/v1/assets/$id/original';

  Future<dynamic> _send(String method, String path, {Object? body, Map<String, String>? query}) async {
    final req = http.Request(method, _u(path, query));
    req.headers.addAll(authHeaders);
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    http.Response res;
    try {
      res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 30)));
    } on SocketException {
      throw ApiException(0, 'Geen verbinding met de server. Controleer je internet en het serveradres.');
    } on TimeoutException {
      throw ApiException(0, 'De server reageert niet.');
    } on HandshakeException {
      throw ApiException(0, 'Beveiligde verbinding mislukt (certificaat?).');
    }
    return _parse(res.statusCode, res.body);
  }

  dynamic _parse(int status, String body) {
    dynamic j;
    try {
      j = body.isEmpty ? {} : jsonDecode(body);
    } catch (_) {
      j = {};
    }
    if (status >= 200 && status < 300) return j;
    final msg = (j is Map && j['error'] is String) ? j['error'] as String : 'Fout $status';
    throw ApiException(status, msg, j is Map ? j['code'] as String? : null);
  }

  Future<Map<String, dynamic>> _get(String p, [Map<String, String>? q]) async =>
      Map<String, dynamic>.from(await _send('GET', p, query: q) as Map);
  Future<Map<String, dynamic>> _post(String p, [Object? body]) async =>
      Map<String, dynamic>.from(await _send('POST', p, body: body ?? {}) as Map);

  // ---------------- inloggen
  Future<Map<String, dynamic>> login(String user, String pass, String device) =>
      _post('/auth/login', {'username': user, 'password': pass, 'client': 'app', 'device': device});
  Future<Map<String, dynamic>> mfa(String mfaToken, String code) =>
      _post('/auth/mfa', {'mfa_token': mfaToken, 'code': code});
  Future<void> logout() async {
    try {
      await _post('/auth/logout');
    } catch (_) {}
  }

  Future<Map<String, dynamic>> me() => _get('/me');
  /// Controleert of het adres een LeliCloud-server is.
  Future<bool> isLeliCloud() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/api/v1/health')).timeout(const Duration(seconds: 10));
      final j = jsonDecode(res.body);
      return j is Map && j['app'] == 'lelicloud';
    } catch (_) {
      return false;
    }
  }

  // ---------------- foto's
  Future<Map<String, dynamic>> assets({String? cursor, bool favorites = false, int limit = 300}) => _get('/assets', {
        'limit': '$limit',
        if (cursor != null) 'cursor': cursor,
        if (favorites) 'favorite': '1',
      });
  Future<Map<String, dynamic>> asset(int id) => _get('/assets/$id');
  Future<Map<String, dynamic>> setFavorite(int id, bool fav) async =>
      Map<String, dynamic>.from(await _send('PATCH', '/assets/$id', body: {'favorite': fav}) as Map);
  Future<void> trash(List<int> ids) => _post('/assets/trash', {'ids': ids});

  // ---------------- albums en delen
  Future<Map<String, dynamic>> albums() => _get('/albums');
  Future<Map<String, dynamic>> album(int id) => _get('/albums/$id');
  Future<Map<String, dynamic>> albumAssets(int id) => _get('/albums/$id/assets');
  Future<Map<String, dynamic>> createAlbum(String name, [List<int> ids = const []]) =>
      _post('/albums', {'name': name, 'ids': ids});
  Future<Map<String, dynamic>> addToAlbum(int id, List<int> ids) => _post('/albums/$id/assets', {'ids': ids});
  Future<Map<String, dynamic>> removeFromAlbum(int id, List<int> ids) =>
      _post('/albums/$id/assets/remove', {'ids': ids});
  Future<void> renameAlbum(int id, String name) => _send('PATCH', '/albums/$id', body: {'name': name});
  Future<void> deleteAlbum(int id) => _send('DELETE', '/albums/$id');
  Future<Map<String, dynamic>> directory() => _get('/users/directory');
  Future<void> addMember(int albumId, int userId, String role) =>
      _post('/albums/$albumId/members', {'user_id': userId, 'role': role});
  Future<void> removeMember(int albumId, int userId) => _send('DELETE', '/albums/$albumId/members/$userId');
  Future<Map<String, dynamic>> createLink(int albumId, int days, bool allowDownload) =>
      _post('/albums/$albumId/links', {'days': days, 'allow_download': allowDownload});
  Future<void> deleteLink(int albumId, String token) =>
      _send('DELETE', '/albums/$albumId/links/${Uri.encodeComponent(token)}');
  String shareUrl(String token) => '$baseUrl/s/$token';

  // ---------------- uploaden
  /// Uploadt één bestand. Geeft true terug als het nieuw was, false als het er al stond.
  Future<bool> upload(File file, String filename, DateTime created) async {
    final req = http.MultipartRequest('POST', _u('/upload'));
    req.headers.addAll(authHeaders);
    req.fields['mtime'] = '${created.millisecondsSinceEpoch}';
    req.files.add(await http.MultipartFile.fromPath('file', file.path, filename: filename));
    http.Response res;
    try {
      res = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 30)));
    } on SocketException {
      throw ApiException(0, 'Verbinding verbroken tijdens uploaden.');
    } on TimeoutException {
      throw ApiException(0, 'Uploaden duurde te lang.');
    }
    final j = _parse(res.statusCode, res.body);
    return !(j is Map && j['duplicate'] == true);
  }
}
