import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// Wat de back-up moet doen. Wordt bij de eerste start gevraagd en is later te wijzigen.
enum BackupMode { all, albums, off }

class Settings {
  static late SharedPreferences _p;
  static const _sec = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static String? _token;

  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    await _p.reload(); // belangrijk in de achtergrondtaak: lees de laatste waarden
    _token = await _sec.read(key: 'token');
  }

  static Api api() => Api(server, _token);
  static bool get loggedIn => _token != null;
  static Future<void> setToken(String? t) async {
    _token = t;
    if (t == null) {
      await _sec.delete(key: 'token');
    } else {
      await _sec.write(key: 'token', value: t);
    }
  }

  static String get server => _p.getString('server') ?? 'https://cloud.lelibyte.nl';
  static Future<void> setServer(String v) => _p.setString('server', v);
  static String get username => _p.getString('username') ?? '';
  static Future<void> setUsername(String v) => _p.setString('username', v);

  static bool get setupDone => _p.getBool('setup_done') ?? false;
  static Future<void> setSetupDone(bool v) => _p.setBool('setup_done', v);

  static BackupMode get mode =>
      BackupMode.values.firstWhere((m) => m.name == _p.getString('backup_mode'), orElse: () => BackupMode.off);
  static Future<void> setMode(BackupMode m) => _p.setString('backup_mode', m.name);

  static List<String> get albumIds => _p.getStringList('backup_albums') ?? const [];
  static Future<void> setAlbumIds(List<String> ids) => _p.setStringList('backup_albums', ids);

  static bool get wifiOnly => _p.getBool('wifi_only') ?? true;
  static Future<void> setWifiOnly(bool v) => _p.setBool('wifi_only', v);

  static bool get videos => _p.getBool('videos') ?? true;
  static Future<void> setVideos(bool v) => _p.setBool('videos', v);

  static String? get lastRun => _p.getString('last_run');
  static String? get lastResult => _p.getString('last_result');
  static Future<void> setLast(String result) async {
    await _p.setString('last_run', DateTime.now().toIso8601String());
    await _p.setString('last_result', result);
  }

  static Future<void> clearAll() async {
    await setToken(null);
    await _p.clear();
    await UploadedStore.clear();
  }
}

/// Welke foto's van deze telefoon al in LeliCloud staan (op id van de fotobibliotheek).
/// Gaat dit bestand verloren, dan is dat niet erg: de server herkent dubbele foto's.
class UploadedStore {
  static Set<String>? _ids;

  static Future<File> _file() async => File('${(await getApplicationSupportDirectory()).path}/uploaded.txt');

  static Future<Set<String>> load() async {
    if (_ids != null) return _ids!;
    final f = await _file();
    _ids = await f.exists() ? (await f.readAsLines()).where((l) => l.isNotEmpty).toSet() : <String>{};
    return _ids!;
  }

  static Future<void> add(String id) async {
    (await load()).add(id);
    await (await _file()).writeAsString('$id\n', mode: FileMode.append, flush: true);
  }

  static Future<void> clear() async {
    _ids = <String>{};
    final f = await _file();
    if (await f.exists()) await f.delete();
  }

  /// In de achtergrondtaak opnieuw inlezen (de app kan intussen ook geüpload hebben)
  static void invalidate() => _ids = null;
}
