import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'photos_screen.dart';
import 'viewer_screen.dart';

const roleName = {'owner': 'eigenaar', 'contributor': 'mag toevoegen', 'viewer': 'mag bekijken'};

Future<String?> askText(BuildContext context, String title, String label, [String value = '']) {
  final c = TextEditingController(text: value);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: label), onSubmitted: (v) => Navigator.pop(ctx, v.trim())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuleren')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Opslaan')),
      ],
    ),
  );
}

/// Kies een album (of maak een nieuw) om foto's aan toe te voegen.
Future<bool?> addToAlbumSheet(BuildContext context, Api api, List<int> ids) async {
  final d = await api.albums();
  final list = [
    ...(d['mine'] as List),
    ...(d['shared'] as List).where((a) => a['role'] == 'contributor'),
  ].map((e) => Map<String, dynamic>.from(e as Map)).toList();
  if (!context.mounted) return null;
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('${ids.length} ${ids.length == 1 ? 'foto' : "foto's"} aan album toevoegen', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.add)),
            title: const Text('Nieuw album'),
            onTap: () async {
              final name = await askText(c, 'Nieuw album', 'Naam');
              if (name == null || name.isEmpty) return;
              final r = await api.createAlbum(name, ids);
              if (c.mounted) Navigator.pop(c, true);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Album "$name" gemaakt met ${r['added']} items')));
            },
          ),
          for (final a in list)
            ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: a['cover'] == null
                      ? const ColoredBox(color: Color(0x221D4ED8), child: Icon(Icons.photo_library_outlined))
                      : Image.network(api.thumbUrl(a['cover'] as int), headers: api.authHeaders, fit: BoxFit.cover),
                ),
              ),
              title: Text(a['name'] as String),
              subtitle: Text('${a['n']} items${a['mine'] == true ? '' : ' · van ${a['owner']}'}'),
              onTap: () async {
                final r = await api.addToAlbum(a['id'] as int, ids);
                if (c.mounted) Navigator.pop(c, true);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r['added']} toegevoegd aan "${a['name']}"')));
              },
            ),
        ]),
      ),
    ),
  );
}

class AlbumsScreen extends StatefulWidget {
  const AlbumsScreen({super.key});
  @override
  State<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends State<AlbumsScreen> {
  final Api api = Settings.api();
  List<Map<String, dynamic>> _mine = [], _shared = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await api.albums();
      setState(() {
        _mine = (d['mine'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _shared = (d['shared'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _error = null;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _new() async {
    final name = await askText(context, 'Nieuw album', 'Naam van het album');
    if (name == null || name.isEmpty) return;
    final r = await api.createAlbum(name);
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumScreen(id: r['id'] as int)));
    _load();
  }

  Widget _grid(List<Map<String, dynamic>> list) {
    final cols = MediaQuery.of(context).size.width > 700 ? 4 : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .78),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final a = list[i];
        final shared = a['mine'] != true || (a['members'] as int? ?? 0) > 0 || (a['links'] as int? ?? 0) > 0;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumScreen(id: a['id'] as int)));
            _load();
          },
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(fit: StackFit.expand, children: [
                  a['cover'] == null
                      ? const ColoredBox(color: Color(0x221D4ED8), child: Icon(Icons.photo_library_outlined, size: 40))
                      : Image.network(api.thumbUrl(a['cover'] as int), headers: api.authHeaders, fit: BoxFit.cover, cacheWidth: 400),
                  if (shared)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: LC.blue,
                        child: a['mine'] == true
                            ? const Icon(Icons.share, size: 14, color: Colors.white)
                            : Text((a['owner'] as String).substring(0, 1), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Text(a['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              '${a['n']} ${a['n'] == 1 ? 'item' : 'items'}${a['mine'] == true ? '' : ' · van ${a['owner']}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
            ),
          ]),
        );
      },
    );
  }

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 10), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Albums')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add), label: const Text('Nieuw album')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
                if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: const TextStyle(color: LC.danger))),
                _title('Mijn albums'),
                _mine.isEmpty
                    ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text("Nog geen albums. Selecteer foto's (lang indrukken) en kies 'Aan album'."))
                    : _grid(_mine),
                _title('Gedeeld met mij'),
                _shared.isEmpty
                    ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Als iemand een album met je deelt, verschijnt het hier.'))
                    : _grid(_shared),
              ]),
            ),
    );
  }
}

class AlbumScreen extends StatefulWidget {
  final int id;
  const AlbumScreen({super.key, required this.id});
  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  final Api api = Settings.api();
  Map<String, dynamic>? _al;
  final items = <Map<String, dynamic>>[];
  final sel = <int>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final al = await api.album(widget.id);
      final r = await api.albumAssets(widget.id);
      setState(() {
        _al = al;
        items
          ..clear()
          ..addAll((r['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  String get _role => _al?['role'] as String? ?? 'viewer';

  Future<void> _addPhotos() async {
    final ids = await Navigator.push<List<int>>(
      context,
      MaterialPageRoute(builder: (_) => PhotosScreen(pick: true, pickTitle: 'Kies foto\'s voor "${_al!['name']}"')),
    );
    if (ids == null || ids.isEmpty) return;
    final r = await api.addToAlbum(widget.id, ids);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r['added']} toegevoegd')));
    _load();
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'rename':
        final name = await askText(context, 'Naam wijzigen', 'Nieuwe naam', _al!['name'] as String);
        if (name == null || name.isEmpty) return;
        await api.renameAlbum(widget.id, name);
        _load();
        break;
      case 'delete':
      case 'leave':
        final leave = v == 'leave';
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(leave ? 'Album verlaten?' : 'Album verwijderen?'),
            content: Text(leave ? "Foto's die jij erin had gezet gaan er ook uit." : "De foto's zelf blijven gewoon bewaard."),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuleren')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(leave ? 'Verlaten' : 'Verwijderen')),
            ],
          ),
        );
        if (ok != true) return;
        if (leave) {
          final me = await api.me();
          await api.removeMember(widget.id, (me['user'] as Map)['id'] as int);
        } else {
          await api.deleteAlbum(widget.id);
        }
        if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _removeSelected() async {
    final r = await api.removeFromAlbum(widget.id, sel.toList());
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r['removed']} uit het album gehaald')));
    setState(sel.clear);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final al = _al;
    final selecting = sel.isNotEmpty;
    return Scaffold(
      appBar: selecting
          ? AppBar(
              leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(sel.clear)),
              title: Text('${sel.length} geselecteerd'),
              actions: [IconButton(tooltip: 'Uit album halen', icon: const Icon(Icons.remove_circle_outline), onPressed: _removeSelected)],
            )
          : AppBar(
              title: Text(al?['name'] as String? ?? 'Album'),
              actions: al == null
                  ? null
                  : [
                      if (_role != 'viewer') IconButton(tooltip: "Foto's toevoegen", icon: const Icon(Icons.add_photo_alternate_outlined), onPressed: _addPhotos),
                      if (_role == 'owner')
                        IconButton(
                          tooltip: 'Delen',
                          icon: const Icon(Icons.share_outlined),
                          onPressed: () async {
                            await showModalBottomSheet(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => ShareSheet(api: api, albumId: widget.id));
                            _load();
                          },
                        ),
                      PopupMenuButton<String>(
                        onSelected: _menu,
                        itemBuilder: (_) => _role == 'owner'
                            ? const [
                                PopupMenuItem(value: 'rename', child: Text('Naam wijzigen')),
                                PopupMenuItem(value: 'delete', child: Text('Album verwijderen')),
                              ]
                            : const [PopupMenuItem(value: 'leave', child: Text('Album verlaten'))],
                      ),
                    ],
            ),
      body: al == null
          ? Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator())
          : DayGrid(
              api: api,
              items: items,
              selecting: selecting,
              selected: sel,
              onRefresh: _load,
              header: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  al['mine'] == true
                      ? ((al['members_list'] as List).isEmpty
                          ? 'Alleen jij${(al['links'] as int? ?? 0) > 0 ? ' · deellink actief' : ''}'
                          : 'Gedeeld met ${(al['members_list'] as List).map((m) => m['display_name']).join(', ')}')
                      : 'Van ${al['owner']} · jij ${roleName[_role]}',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ),
              onTap: (i) {
                if (selecting) {
                  setState(() {
                    final id = items[i]['id'] as int;
                    sel.contains(id) ? sel.remove(id) : sel.add(id);
                  });
                } else {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => ViewerScreen(api: api, items: items, index: i)));
                }
              },
              onLongPress: _role == 'viewer' ? null : (i) => setState(() => sel.add(items[i]['id'] as int)),
            ),
    );
  }
}

/// Delen: met LeliCloud-gebruikers en via een link.
class ShareSheet extends StatefulWidget {
  final Api api;
  final int albumId;
  const ShareSheet({super.key, required this.api, required this.albumId});
  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  Map<String, dynamic>? _al;
  List<Map<String, dynamic>> _dir = [];
  int? _pickUser;
  String _pickRole = 'viewer';
  int _days = 7;
  bool _download = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final al = await widget.api.album(widget.albumId);
    final dir = await widget.api.directory();
    final members = (al['members_list'] as List).map((m) => m['id']).toSet();
    setState(() {
      _al = al;
      _dir = (dir['users'] as List).map((e) => Map<String, dynamic>.from(e as Map)).where((u) => !members.contains(u['id'])).toList();
      _pickUser = null;
    });
  }

  Widget _roleMenu(String value, ValueChanged<String> onChanged) => DropdownButton<String>(
        value: value,
        underline: const SizedBox(),
        items: const [
          DropdownMenuItem(value: 'viewer', child: Text('mag bekijken')),
          DropdownMenuItem(value: 'contributor', child: Text('mag toevoegen')),
        ],
        onChanged: (v) => onChanged(v!),
      );

  @override
  Widget build(BuildContext context) {
    final al = _al;
    if (al == null) return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
    final members = (al['members_list'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final links = ((al['links_list'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final api = widget.api;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .85),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
            Text('"${al['name']}" delen', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            const Text('Met LeliCloud-gebruikers', style: TextStyle(fontWeight: FontWeight.w600)),
            for (final m in members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Text((m['display_name'] as String).substring(0, 1).toUpperCase())),
                title: Text(m['display_name'] as String),
                subtitle: Text('@${m['username']}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  _roleMenu(m['role'] as String, (v) async {
                    await api.addMember(widget.albumId, m['id'] as int, v);
                    _load();
                  }),
                  IconButton(
                    tooltip: 'Niet meer delen',
                    icon: const Icon(Icons.close, color: LC.danger),
                    onPressed: () async {
                      await api.removeMember(widget.albumId, m['id'] as int);
                      _load();
                    },
                  ),
                ]),
              ),
            if (members.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Nog met niemand gedeeld.')),
            if (_dir.isNotEmpty)
              Row(children: [
                Expanded(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    value: _pickUser,
                    hint: const Text('Kies een persoon…'),
                    items: [for (final u in _dir) DropdownMenuItem(value: u['id'] as int, child: Text('${u['display_name']}'))],
                    onChanged: (v) => setState(() => _pickUser = v),
                  ),
                ),
                _roleMenu(_pickRole, (v) => setState(() => _pickRole = v)),
                IconButton.filled(
                  icon: const Icon(Icons.person_add_alt_1),
                  onPressed: _pickUser == null
                      ? null
                      : () async {
                          await api.addMember(widget.albumId, _pickUser!, _pickRole);
                          _load();
                        },
                ),
              ]),
            const Divider(height: 32),
            const Text('Met een link (zonder account)', style: TextStyle(fontWeight: FontWeight.w600)),
            for (final l in links)
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: l['active'] == true,
                leading: const Icon(Icons.link),
                title: Text(l['active'] == true ? (l['expires_at'] == null ? 'Verloopt nooit' : 'Geldig tot ${(l['expires_at'] as String).substring(0, 10)}') : 'Verlopen'),
                subtitle: Text('${l['allow_download'] == 1 ? 'downloaden mag' : 'alleen bekijken'} · ${l['views']}× bekeken'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (l['active'] == true)
                    IconButton(tooltip: 'Delen', icon: const Icon(Icons.ios_share), onPressed: () => Share.share(api.shareUrl(l['token'] as String), subject: al['name'] as String)),
                  IconButton(
                    tooltip: 'Intrekken',
                    icon: const Icon(Icons.close, color: LC.danger),
                    onPressed: () async {
                      await api.deleteLink(widget.albumId, l['token'] as String);
                      _load();
                    },
                  ),
                ]),
              ),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
              DropdownButton<int>(
                value: _days,
                items: const [
                  DropdownMenuItem(value: 7, child: Text('7 dagen')),
                  DropdownMenuItem(value: 30, child: Text('30 dagen')),
                  DropdownMenuItem(value: 0, child: Text('Verloopt nooit')),
                ],
                onChanged: (v) => setState(() => _days = v!),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Checkbox(value: _download, onChanged: (v) => setState(() => _download = v!)),
                const Text('Downloaden mag'),
              ]),
              FilledButton.icon(
                icon: const Icon(Icons.add_link),
                label: const Text('Link maken en delen'),
                onPressed: () async {
                  final r = await api.createLink(widget.albumId, _days, _download);
                  await Share.share(api.shareUrl(r['token'] as String), subject: al['name'] as String);
                  _load();
                },
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
