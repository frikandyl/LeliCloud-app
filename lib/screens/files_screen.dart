import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../settings.dart';
import '../theme.dart';
import 'albums_screen.dart' show askText;

List<Map<String, dynamic>> _maps(dynamic l) => (l as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// Icoon per soort bestand.
IconData fileIcon(Map<String, dynamic> f) {
  if (f['is_dir'] == true) return Icons.folder;
  switch (f['preview']) {
    case 'image':
      return Icons.image_outlined;
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'video':
      return Icons.movie_outlined;
    case 'audio':
      return Icons.audiotrack_outlined;
    case 'text':
      return Icons.description_outlined;
  }
  const zip = {'zip', 'rar', '7z', 'tar', 'gz'};
  const sheet = {'xls', 'xlsx', 'ods', 'csv'};
  const doc = {'doc', 'docx', 'odt', 'rtf'};
  final e = f['ext'] as String? ?? '';
  if (zip.contains(e)) return Icons.folder_zip_outlined;
  if (sheet.contains(e)) return Icons.table_chart_outlined;
  if (doc.contains(e)) return Icons.article_outlined;
  return Icons.insert_drive_file_outlined;
}

/// Bestanden: je eigen Drive. [parent] null = de hoofdmap.
class FilesScreen extends StatefulWidget {
  final int? parent;
  final String? title;
  const FilesScreen({super.key, this.parent, this.title});
  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  final Api api = Settings.api();
  List<Map<String, dynamic>> _items = [];
  String _view = 'mine'; // alleen in de hoofdmap: 'mine' of 'shared'
  String _role = 'owner';
  bool _loading = true;
  String? _error;
  String? _busy; // tekst tijdens uploaden/downloaden

  bool get _root => widget.parent == null;
  bool get _canWrite => _root ? _view == 'mine' : (_role == 'owner' || _role == 'editor');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await api.files(parent: widget.parent, view: _view);
      setState(() {
        _items = _maps(d['items']);
        _role = d['role'] as String? ?? 'owner';
        _error = null;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.status == 404 && _root ? 'Werk de server bij naar LeliCloud 0.8.0 of nieuwer voor Bestanden.' : e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _newFolder() async {
    final name = await askText(context, 'Nieuwe map', 'Naam van de map');
    if (name == null || name.trim().isEmpty) return;
    try {
      await api.newFolder(name.trim(), widget.parent);
      _load();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _upload() async {
    final res = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (res == null || res.files.isEmpty) return;
    var ok = 0;
    final failed = <String>[];
    for (var i = 0; i < res.files.length; i++) {
      final p = res.files[i];
      if (p.path == null) continue;
      setState(() => _busy = 'Uploaden ${i + 1} van ${res.files.length}: ${p.name}');
      try {
        await api.uploadFile(File(p.path!), p.name, widget.parent);
        ok++;
      } on ApiException catch (e) {
        failed.add('${p.name}: ${e.message}');
      }
    }
    setState(() => _busy = null);
    _snack(failed.isEmpty ? '$ok geüpload' : '$ok geüpload, ${failed.length} mislukt: ${failed.first}');
    _load();
  }

  /// Downloadt naar een tijdelijke map en opent het deelmenu: openen in een andere app, opslaan, versturen.
  Future<void> _openWith(Map<String, dynamic> f) async {
    final dir = await getTemporaryDirectory();
    final dest = '${dir.path}/${f['name']}';
    setState(() => _busy = 'Downloaden: ${f['name']}');
    try {
      await api.downloadFile(f['id'] as int, dest, progress: (got, total) {
        if (total > 0 && mounted) setState(() => _busy = 'Downloaden: ${f['name']} (${(got / total * 100).round()}%)');
      });
      if (!mounted) return;
      setState(() => _busy = null);
      await Share.shareXFiles([XFile(dest, mimeType: f['mime'] as String?)], subject: f['name'] as String);
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _viewImage(Map<String, dynamic> f) {
    final heic = const {'heic', 'heif', 'tif', 'tiff'}.contains(f['ext']);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black54,
            foregroundColor: Colors.white,
            title: Text(f['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 16)),
            actions: [IconButton(icon: const Icon(Icons.ios_share), onPressed: () => _openWith(f))],
          ),
          body: InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Image.network(
                heic ? api.fileThumbUrl(f['id'] as int) : api.fileContentUrl(f['id'] as int, inline: true),
                headers: api.authHeaders,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _actions(Map<String, dynamic> f) async {
    final dir = f['is_dir'] == true;
    final a = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: Icon(fileIcon(f)), title: Text(f['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(dir ? '${f['items'] ?? 0} items' : fmtBytes(f['size'] as num?))),
          const Divider(height: 1),
          if (dir) ListTile(leading: const Icon(Icons.folder_open), title: const Text('Openen'), onTap: () => Navigator.pop(c, 'open')),
          if (!dir && f['preview'] == 'image') ListTile(leading: const Icon(Icons.visibility_outlined), title: const Text('Bekijken'), onTap: () => Navigator.pop(c, 'view')),
          if (!dir) ListTile(leading: const Icon(Icons.ios_share), title: const Text('Openen in andere app / delen'), onTap: () => Navigator.pop(c, 'share')),
          if (_canWrite && !(_root && _view == 'shared'))
            ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Naam wijzigen'), onTap: () => Navigator.pop(c, 'rename')),
          if (_canWrite && !(_root && _view == 'shared'))
            ListTile(leading: const Icon(Icons.delete_outline, color: LC.danger), title: const Text('Verwijderen'), onTap: () => Navigator.pop(c, 'trash')),
        ]),
      ),
    );
    if (!mounted || a == null) return;
    switch (a) {
      case 'open':
        _open(f);
      case 'view':
        _viewImage(f);
      case 'share':
        _openWith(f);
      case 'rename':
        {
          final name = await askText(context, 'Naam wijzigen', 'Nieuwe naam', f['name'] as String);
          if (name == null || name.trim().isEmpty || name == f['name']) return;
          try {
            await api.renameFile(f['id'] as int, name.trim());
            _load();
          } on ApiException catch (e) {
            _snack(e.message);
          }
        }
      case 'trash':
        await api.trashFiles([f['id'] as int]);
        _snack('Naar de prullenbak (terugzetten kan via de website)');
        _load();
    }
  }

  Future<void> _open(Map<String, dynamic> f) async {
    if (f['is_dir'] == true) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => FilesScreen(parent: f['id'] as int, title: f['name'] as String)));
      _load();
    } else if (f['preview'] == 'image') {
      _viewImage(f);
    } else {
      _openWith(f);
    }
  }

  Widget _leading(Map<String, dynamic> f) {
    final icon = Icon(fileIcon(f), size: 30, color: f['is_dir'] == true ? LC.blue : Theme.of(context).hintColor);
    if (f['thumb'] != true) return SizedBox(width: 44, height: 44, child: Center(child: icon));
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: Image.network(api.fileThumbUrl(f['id'] as int),
          headers: api.authHeaders, width: 44, height: 44, fit: BoxFit.cover, cacheWidth: 132,
          errorBuilder: (_, __, ___) => SizedBox(width: 44, height: 44, child: Center(child: icon))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hint = TextStyle(fontSize: 12, color: Theme.of(context).hintColor);
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = ListView(children: [Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))]);
    } else if (_items.isEmpty) {
      body = ListView(children: [
        const SizedBox(height: 100),
        Icon(_view == 'shared' && _root ? Icons.folder_shared_outlined : Icons.folder_open, size: 56, color: Theme.of(context).hintColor),
        const SizedBox(height: 12),
        Center(
          child: Text(_view == 'shared' && _root
              ? 'Nog niets met je gedeeld.'
              : _canWrite
                  ? 'Nog leeg. Tik op + om iets te uploaden.'
                  : 'Deze map is leeg.'),
        ),
      ]);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
        itemBuilder: (_, i) {
          final f = _items[i];
          final dir = f['is_dir'] == true;
          final when = parseDate(f['modified_at'] as String?);
          final sub = [
            if (f['owner'] != null) 'van ${f['owner']}',
            dir ? '${f['items'] ?? 0} items' : fmtBytes(f['size'] as num?),
            if (when != null) fmtDay.format(when),
          ].join(' · ');
          return ListTile(
            leading: _leading(f),
            title: Text(f['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(sub, style: hint),
            trailing: IconButton(icon: const Icon(Icons.more_vert), onPressed: () => _actions(f)),
            onTap: () => _open(f),
            onLongPress: () => _actions(f),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'Bestanden'),
        actions: [if (_canWrite) IconButton(tooltip: 'Nieuwe map', icon: const Icon(Icons.create_new_folder_outlined), onPressed: _newFolder)],
        bottom: _root
            ? PreferredSize(
                preferredSize: const Size.fromHeight(52),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'mine', label: Text('Mijn bestanden'), icon: Icon(Icons.folder_outlined)),
                      ButtonSegment(value: 'shared', label: Text('Gedeeld met mij'), icon: Icon(Icons.folder_shared_outlined)),
                    ],
                    selected: {_view},
                    onSelectionChanged: (s) {
                      setState(() {
                        _view = s.first;
                        _loading = true;
                      });
                      _load();
                    },
                  ),
                ),
              )
            : null,
      ),
      floatingActionButton: _canWrite && _busy == null
          ? FloatingActionButton.extended(onPressed: _upload, icon: const Icon(Icons.upload), label: const Text('Uploaden'))
          : null,
      body: Column(children: [
        if (_busy != null) ...[
          const LinearProgressIndicator(),
          Padding(padding: const EdgeInsets.all(8), child: Text(_busy!, style: hint, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
        Expanded(child: RefreshIndicator(onRefresh: _load, child: body)),
      ]),
    );
  }
}
