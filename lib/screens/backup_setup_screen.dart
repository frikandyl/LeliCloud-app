import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../backup.dart';
import '../main.dart';
import '../settings.dart';
import '../theme.dart';

/// Wordt bij de eerste start getoond, en later via Back-up → Instellingen.
class BackupSetupScreen extends StatefulWidget {
  final bool firstRun;
  const BackupSetupScreen({super.key, this.firstRun = false});
  @override
  State<BackupSetupScreen> createState() => _BackupSetupScreenState();
}

class _BackupSetupScreenState extends State<BackupSetupScreen> {
  late BackupMode _mode = widget.firstRun ? BackupMode.all : Settings.mode;
  late bool _wifiOnly = Settings.wifiOnly;
  late bool _videos = Settings.videos;
  late final Set<String> _albums = Settings.albumIds.toSet();
  List<(AssetPathEntity, int)>? _deviceAlbums;
  bool _noAccess = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (_mode == BackupMode.albums) _loadAlbums();
  }

  Future<void> _loadAlbums() async {
    if (!await Backup.requestPermission()) {
      setState(() => _noAccess = true);
      return;
    }
    final paths = await Backup.deviceAlbums();
    final list = <(AssetPathEntity, int)>[];
    for (final p in paths) {
      if (p.isAll) continue;
      list.add((p, await p.assetCountAsync));
    }
    list.sort((a, b) => b.$2.compareTo(a.$2));
    if (mounted) setState(() => _deviceAlbums = list);
  }

  Future<void> _save() async {
    if (_mode == BackupMode.albums && _albums.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kies minstens één album, of kies een andere optie.')));
      return;
    }
    setState(() => _saving = true);
    if (_mode != BackupMode.off && !await Backup.requestPermission()) {
      setState(() {
        _saving = false;
        _noAccess = true;
      });
      return;
    }
    await Settings.setMode(_mode);
    await Settings.setWifiOnly(_wifiOnly);
    await Settings.setVideos(_videos);
    await Settings.setAlbumIds(_albums.toList());
    await Settings.setSetupDone(true);
    await Backup.schedule();
    if (!mounted) return;
    if (widget.firstRun) {
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeShell()), (_) => false);
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Widget _option(BackupMode m, IconData icon, String title, String sub) {
    final sel = _mode == m;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: sel ? LC.blue : Theme.of(context).dividerColor.withOpacity(.3), width: sel ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          setState(() => _mode = m);
          if (m == BackupMode.albums && _deviceAlbums == null) _loadAlbums();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Icon(icon, color: sel ? LC.blue : null),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
              ]),
            ),
            Icon(sel ? Icons.radio_button_checked : Icons.radio_button_off, color: sel ? LC.blue : null),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.firstRun ? 'Back-up instellen' : 'Back-up-instellingen'), automaticallyImplyLeading: !widget.firstRun),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.firstRun) ...[
          Text('Welkom bij LeliCloud!', style: h.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text("LeliCloud kan de foto's en video's op deze telefoon automatisch bewaren op je eigen server. "
              'Je kunt dit later altijd wijzigen onder Account → Back-up.'),
          const SizedBox(height: 20),
        ],
        Text('Wat wil je back-uppen?', style: h.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        _option(BackupMode.all, Icons.photo_library, 'Hele camerarol', "Alle foto's en video's op deze telefoon"),
        _option(BackupMode.albums, Icons.folder_special, 'Alleen gekozen albums', 'Jij kiest welke albums (bijv. Camera, WhatsApp)'),
        _option(BackupMode.off, Icons.cloud_off, 'Geen automatische back-up', "Alleen foto's bekijken in de app"),
        if (_mode == BackupMode.albums) ...[
          const SizedBox(height: 8),
          if (_noAccess)
            const Padding(padding: EdgeInsets.all(8), child: Text("Geef LeliCloud toegang tot je foto's in de instellingen van je telefoon.", style: TextStyle(color: LC.danger)))
          else if (_deviceAlbums == null)
            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
          else
            Card(
              child: Column(children: [
                for (final (p, n) in _deviceAlbums!)
                  CheckboxListTile(
                    value: _albums.contains(p.id),
                    onChanged: (v) => setState(() => v == true ? _albums.add(p.id) : _albums.remove(p.id)),
                    title: Text(p.name),
                    subtitle: Text('$n items'),
                  ),
              ]),
            ),
        ],
        if (_mode != BackupMode.off) ...[
          const SizedBox(height: 20),
          Text('Wanneer?', style: h.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Card(
            child: Column(children: [
              RadioListTile<bool>(
                value: true,
                groupValue: _wifiOnly,
                onChanged: (v) => setState(() => _wifiOnly = v!),
                title: const Text('Alleen via wifi'),
                subtitle: const Text('Kost geen mobiele data'),
              ),
              RadioListTile<bool>(
                value: false,
                groupValue: _wifiOnly,
                onChanged: (v) => setState(() => _wifiOnly = v!),
                title: const Text('Ook via mobiele data (4G/5G)'),
                subtitle: const Text("Direct bewaard, kan veel data kosten bij video's"),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              value: _videos,
              onChanged: (v) => setState(() => _videos = v),
              title: const Text("Video's meenemen"),
              subtitle: const Text("Video's tellen flink mee voor je opslag"),
            ),
          ),
          if (Platform.isIOS)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Op iPhone loopt de back-up als de app open is. Open LeliCloud af en toe, dan worden nieuwe foto\'s meteen bewaard.',
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
              ),
            ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(widget.firstRun ? (_mode == BackupMode.off ? 'Verder' : 'Back-up starten') : 'Opslaan'),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
