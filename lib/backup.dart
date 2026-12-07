import 'dart:io';
import 'dart:ui';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:workmanager/workmanager.dart';

import 'api.dart';
import 'settings.dart';

class BackupStatus {
  final bool running;
  final int total; // nog te doen bij de start van deze ronde
  final int done;
  final int uploaded;
  final int failed;
  final String? message;
  const BackupStatus({this.running = false, this.total = 0, this.done = 0, this.uploaded = 0, this.failed = 0, this.message});
}

/// De automatische back-up van de fotobibliotheek op de telefoon.
/// Werkt in de app (voorgrond) én in een achtergrondtaak op Android.
class Backup {
  static final status = ValueNotifier<BackupStatus>(const BackupStatus());
  static bool _running = false;
  static bool _stop = false;
  static const taskName = 'lelicloud-backup';

  /// Toegang tot foto's vragen (ook de locatie in de foto's, anders haalt Android die eruit).
  static Future<bool> requestPermission() async {
    final ps = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(type: RequestType.common, mediaLocation: true),
      ),
    );
    return ps.hasAccess;
  }

  static RequestType get _type => Settings.videos ? RequestType.common : RequestType.image;

  /// Albums op de telefoon, voor de keuze "alleen gekozen albums".
  static Future<List<AssetPathEntity>> deviceAlbums() async {
    final paths = await PhotoManager.getAssetPathList(type: RequestType.common, hasAll: true);
    return paths;
  }

  static Future<bool> _networkOk() async {
    if (!Settings.wifiOnly) return true;
    final r = await Connectivity().checkConnectivity();
    return r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
  }

  /// Alle foto's/video's die volgens de instellingen geback-upt moeten worden.
  static Future<List<AssetEntity>> _candidates() async {
    final List<AssetPathEntity> paths;
    if (Settings.mode == BackupMode.all) {
      paths = await PhotoManager.getAssetPathList(type: _type, onlyAll: true);
    } else {
      final wanted = Settings.albumIds.toSet();
      paths = (await PhotoManager.getAssetPathList(type: _type)).where((p) => wanted.contains(p.id)).toList();
    }
    final seen = <String>{};
    final out = <AssetEntity>[];
    for (final p in paths) {
      final count = await p.assetCountAsync;
      for (var page = 0; page * 200 < count; page++) {
        for (final a in await p.getAssetListPaged(page: page, size: 200)) {
          if (seen.add(a.id)) out.add(a);
        }
      }
    }
    return out;
  }

  /// Hoeveel staat er al in LeliCloud, en hoeveel nog niet.
  static Future<(int done, int total)> counts() async {
    if (Settings.mode == BackupMode.off) return (0, 0);
    final all = await _candidates();
    final up = await UploadedStore.load();
    return (all.where((a) => up.contains(a.id)).length, all.length);
  }

  static void stop() => _stop = true;

  /// Eén back-upronde. Geeft een korte uitkomst terug (voor het scherm en de melding).
  static Future<String> run({bool background = false, Duration? maxTime}) async {
    if (_running) return 'Back-up loopt al';
    if (Settings.mode == BackupMode.off) return 'Back-up staat uit';
    if (!Settings.loggedIn) return 'Niet ingelogd';
    _running = true;
    _stop = false;
    final deadline = maxTime == null ? null : DateTime.now().add(maxTime);
    var uploaded = 0, failed = 0, done = 0;
    String result;
    void report(int total, [String? msg]) => status.value =
        BackupStatus(running: true, total: total, done: done, uploaded: uploaded, failed: failed, message: msg);
    try {
      if (!await _networkOk()) {
        result = 'Wacht op wifi';
        return result;
      }
      if (background) {
        await PhotoManager.setIgnorePermissionCheck(true);
      } else if (!await requestPermission()) {
        result = 'Geen toegang tot je foto\'s. Geef LeliCloud toegang in de instellingen van je telefoon.';
        return result;
      }
      report(0, 'Foto\'s zoeken…');
      final up = await UploadedStore.load();
      final todo = (await _candidates()).where((a) => !up.contains(a.id)).toList();
      final Api api = Settings.api();
      report(todo.length);
      result = todo.isEmpty ? 'Alles is geback-upt' : '';
      for (final a in todo) {
        if (_stop) {
          result = 'Gestopt';
          break;
        }
        if (deadline != null && DateTime.now().isAfter(deadline)) {
          result = 'Wordt later voortgezet';
          break;
        }
        if (done % 25 == 0 && done > 0 && !await _networkOk()) {
          result = 'Wacht op wifi';
          break;
        }
        try {
          final file = await a.originFile;
          if (file == null) {
            failed++;
          } else {
            var name = await a.titleAsync;
            if (name.isEmpty) name = 'IMG_${a.id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}.${a.type == AssetType.video ? 'mp4' : 'jpg'}';
            await api.upload(file, name, a.createDateTime);
            await UploadedStore.add(a.id);
            uploaded++;
            if (Platform.isIOS) {
              try {
                await file.delete(); // iOS maakt een tijdelijke kopie
              } catch (_) {}
            }
          }
        } on ApiException catch (e) {
          if (e.status == 401) {
            result = 'Log opnieuw in';
            break;
          }
          if (e.status == 507) {
            result = e.message; // opslag vol
            break;
          }
          if (e.status == 0) {
            result = e.message; // geen verbinding
            break;
          }
          failed++; // bijv. onbekend bestandstype: overslaan
          if (e.status == 415) await UploadedStore.add(a.id);
        } catch (_) {
          failed++;
        }
        done++;
        if (done % 20 == 0) await PhotoManager.clearFileCache();
        report(todo.length);
      }
      if (result.isEmpty) {
        result = failed > 0 ? 'Klaar, $failed overgeslagen' : 'Alles is geback-upt';
      }
    } catch (e) {
      result = 'Back-up mislukt: $e';
    } finally {
      _running = false;
      try {
        await PhotoManager.clearFileCache();
      } catch (_) {}
    }
    await Settings.setLast(uploaded > 0 ? '$result ($uploaded nieuw)' : result);
    status.value = BackupStatus(running: false, done: done, uploaded: uploaded, failed: failed, message: result);
    return result;
  }

  /// Achtergrondtaak (alleen Android; iOS staat dat voor zelf geïnstalleerde apps nauwelijks toe).
  static Future<void> schedule() async {
    if (!Platform.isAndroid) return;
    await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
    if (Settings.mode == BackupMode.off || !Settings.loggedIn) {
      await Workmanager().cancelByUniqueName(taskName);
      return;
    }
    await Workmanager().registerPeriodicTask(
      taskName,
      taskName,
      frequency: const Duration(minutes: 30),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      constraints: Constraints(
        networkType: Settings.wifiOnly ? NetworkType.unmetered : NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
    );
  }
}

/// Startpunt van de Android-achtergrondtaak.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await Settings.init();
    UploadedStore.invalidate();
    await Backup.run(background: true, maxTime: const Duration(minutes: 8));
    return true;
  });
}
