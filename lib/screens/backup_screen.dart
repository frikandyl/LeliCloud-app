import 'dart:io';

import 'package:flutter/material.dart';

import '../backup.dart';
import '../settings.dart';
import '../theme.dart';
import 'backup_setup_screen.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  (int, int)? _counts;
  bool _counting = false;

  @override
  void initState() {
    super.initState();
    _count();
    Backup.status.addListener(_onStatus);
  }

  @override
  void dispose() {
    Backup.status.removeListener(_onStatus);
    super.dispose();
  }

  void _onStatus() {
    if (!Backup.status.value.running) _count();
  }

  Future<void> _count() async {
    if (_counting || Settings.mode == BackupMode.off) return;
    _counting = true;
    try {
      if (await Backup.requestPermission()) {
        final c = await Backup.counts();
        if (mounted) setState(() => _counts = c);
      }
    } catch (_) {
    } finally {
      _counting = false;
    }
  }

  String _modeText() {
    switch (Settings.mode) {
      case BackupMode.all:
        return 'Hele camerarol';
      case BackupMode.albums:
        final n = Settings.albumIds.length;
        return '$n ${n == 1 ? 'gekozen album' : 'gekozen albums'}';
      case BackupMode.off:
        return 'Uit';
    }
  }

  @override
  Widget build(BuildContext context) {
    final off = Settings.mode == BackupMode.off;
    final last = Settings.lastRun == null ? null : DateTime.tryParse(Settings.lastRun!);
    return Scaffold(
      appBar: AppBar(title: const Text('Back-up')),
      body: ValueListenableBuilder<BackupStatus>(
        valueListenable: Backup.status,
        builder: (context, st, _) {
          final c = _counts;
          final pct = (c == null || c.$2 == 0) ? (off ? 0.0 : 1.0) : c.$1 / c.$2;
          return RefreshIndicator(
            onRefresh: _count,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: Stack(alignment: Alignment.center, children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: st.running && st.total > 0 ? st.done / st.total : pct,
                            strokeWidth: 12,
                            backgroundColor: LC.blue.withOpacity(.12),
                            strokeCap: StrokeCap.round,
                          ),
                        ),
                        Icon(
                          off ? Icons.cloud_off : (st.running ? Icons.cloud_upload : Icons.cloud_done),
                          size: 52,
                          color: off ? Theme.of(context).hintColor : LC.blue,
                        ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      off
                          ? 'Automatische back-up staat uit'
                          : st.running
                              ? (st.total == 0 ? (st.message ?? 'Bezig…') : 'Bezig: ${st.done} van ${st.total}')
                              : (c == null ? 'Tellen…' : '${c.$1} van ${c.$2} staan in LeliCloud'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    if (!off && !st.running && Settings.lastResult != null)
                      Text(
                        '${Settings.lastResult}${last == null ? '' : ' · ${fmtFull.format(last)}'}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).hintColor),
                      ),
                    const SizedBox(height: 16),
                    if (!off)
                      st.running
                          ? OutlinedButton.icon(onPressed: Backup.stop, icon: const Icon(Icons.stop), label: const Text('Stoppen'))
                          : FilledButton.icon(
                              onPressed: () async {
                                final r = await Backup.run();
                                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r)));
                                setState(() {});
                              },
                              icon: const Icon(Icons.cloud_upload),
                              label: const Text('Nu back-uppen'),
                            ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(children: [
                  ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Wat'), subtitle: Text(_modeText())),
                  if (!off) ...[
                    ListTile(
                      leading: Icon(Settings.wifiOnly ? Icons.wifi : Icons.signal_cellular_alt),
                      title: const Text('Wanneer'),
                      subtitle: Text(Settings.wifiOnly ? 'Alleen via wifi' : 'Ook via mobiele data'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.videocam_outlined),
                      title: const Text("Video's"),
                      subtitle: Text(Settings.videos ? 'Worden meegenomen' : 'Worden overgeslagen'),
                    ),
                  ],
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: const Text('Instellingen wijzigen'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const BackupSetupScreen()));
                      if (changed == true) {
                        setState(() => _counts = null);
                        _count();
                        if (Settings.mode != BackupMode.off) Backup.run();
                      }
                    },
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Text(
                Platform.isIOS
                    ? "Op iPhone loopt de back-up als LeliCloud open is. Open de app af en toe, dan worden nieuwe foto's meteen bewaard."
                    : "LeliCloud back-upt ongeveer elk half uur op de achtergrond${Settings.wifiOnly ? ' als je op wifi zit' : ''}, en meteen als je de app opent.",
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
              ),
            ]),
          );
        },
      ),
    );
  }
}
