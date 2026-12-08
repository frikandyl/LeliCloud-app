import 'package:flutter/material.dart';

import '../api.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/thumb.dart';
import 'albums_screen.dart' show askText;
import 'viewer_screen.dart';

/// Rond portretje van een gezicht. Zonder gezicht: een vraagteken.
class FaceAvatar extends StatelessWidget {
  final Api api;
  final int? faceId;
  final double size;
  const FaceAvatar({super.key, required this.api, required this.faceId, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121D3D) : const Color(0xFFE8ECF5);
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: faceId == null
            ? ColoredBox(color: bg, child: Icon(Icons.person, size: size * .55, color: Theme.of(context).hintColor))
            : Image.network(
                api.faceUrl(faceId!),
                headers: api.authHeaders,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (_, __, ___) => ColoredBox(color: bg),
              ),
      ),
    );
  }
}

List<Map<String, dynamic>> _maps(dynamic l) => (l as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// Alle personen: eerst met naam, daarna "nog geen naam".
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});
  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final Api api = Settings.api();
  List<Map<String, dynamic>> _people = [];
  bool _loading = true;
  bool _enabled = true;
  bool _serverActive = true;
  int _pending = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await api.people();
      setState(() {
        _people = _maps(d['people']);
        _enabled = d['enabled'] == true;
        _serverActive = (d['server'] as Map?)?['active'] == true;
        _pending = d['pending'] as int? ?? 0;
        _error = null;
      });
    } on ApiException catch (e) {
      // Oudere server zonder personen
      setState(() => _error = e.status == 404 ? 'Werk de server bij naar LeliCloud 0.7.0 of nieuwer voor personen.' : e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Map<String, dynamic> p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PersonScreen(id: p['id'] as int)));
    _load();
  }

  Widget _grid(List<Map<String, dynamic>> list) {
    final cols = MediaQuery.of(context).size.width > 700 ? 6 : 3;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, crossAxisSpacing: 12, mainAxisSpacing: 14, childAspectRatio: .72),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i];
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _open(p),
          child: Column(children: [
            LayoutBuilder(builder: (_, c) => FaceAvatar(api: api, faceId: p['cover'] as int?, size: c.maxWidth)),
            const SizedBox(height: 6),
            Text(
              p['name'] as String? ?? 'Naam toevoegen',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w600, color: p['name'] == null ? LC.blue : null),
            ),
            Text("${p['n']} foto${p['n'] == 1 ? '' : "'s"}", style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          ]),
        );
      },
    );
  }

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 10), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)));

  Widget _message(IconData icon, String title, String text, [Widget? action]) => ListView(children: [
        const SizedBox(height: 100),
        Icon(icon, size: 56, color: Theme.of(context).hintColor),
        const SizedBox(height: 12),
        Center(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        Padding(padding: const EdgeInsets.fromLTRB(32, 8, 32, 16), child: Text(text, textAlign: TextAlign.center)),
        if (action != null) Center(child: action),
      ]);

  @override
  Widget build(BuildContext context) {
    final named = _people.where((p) => p['name'] != null).toList();
    final unnamed = _people.where((p) => p['name'] == null).toList();
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = _message(Icons.cloud_off, 'Personen', _error!);
    } else if (!_enabled) {
      body = _message(
        Icons.face_retouching_off,
        'Gezichtsherkenning staat uit',
        'Zet het aan om je foto\'s te filteren op wie erop staat. Alles gebeurt op je eigen server.',
        _serverActive
            ? FilledButton(
                onPressed: () async {
                  await api.setFacesEnabled(true);
                  _load();
                },
                child: const Text('Aanzetten'),
              )
            : null,
      );
    } else if (_people.isEmpty) {
      body = _message(
        Icons.groups_outlined,
        'Nog geen personen',
        _pending > 0
            ? "De server doorzoekt nog $_pending foto's. Personen verschijnen vanzelf zodra iemand op minstens drie foto's is gevonden."
            : "Zodra iemand op minstens drie foto's is gevonden, verschijnt hij of zij hier. Jij geeft daarna de naam.",
      );
    } else {
      body = ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        if (_pending > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Expanded(child: Text("Nog $_pending foto's te doorzoeken", style: TextStyle(color: Theme.of(context).hintColor))),
            ]),
          ),
        if (named.isNotEmpty) ...[_title('Personen'), _grid(named)],
        if (unnamed.isNotEmpty) ...[_title('Nog geen naam'), _grid(unnamed)],
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Personen')),
      body: RefreshIndicator(onRefresh: _load, child: body),
    );
  }
}

/// Alle foto's van één persoon, met naam wijzigen en samenvoegen.
class PersonScreen extends StatefulWidget {
  final int id;
  const PersonScreen({super.key, required this.id});
  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  final Api api = Settings.api();
  late int _id = widget.id;
  Map<String, dynamic>? _p;
  final items = <Map<String, dynamic>>[];
  String? _next;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final p = await api.person(_id);
    setState(() => _p = p);
    await _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (!reset && _next == null)) return;
    setState(() => _loading = true);
    try {
      final r = await api.assets(person: _id, cursor: reset ? null : _next);
      setState(() {
        if (reset) items.clear();
        items.addAll(_maps(r['items']));
        _next = r['next'] as String?;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _merge(int into) async {
    final r = await api.mergePerson(_id, into);
    _id = r['id'] as int;
    _snack(r['name'] != null ? 'Samengevoegd met ${r['name']}' : 'Samengevoegd');
    _reload();
  }

  Future<void> _rename() async {
    final name = await askText(context, _p?['name'] == null ? 'Wie is dit?' : 'Naam wijzigen', 'Naam', _p?['name'] as String? ?? '');
    if (name == null || name.trim().isEmpty) return;
    try {
      await api.updatePerson(_id, {'name': name.trim()});
      _reload();
    } on ApiException catch (e) {
      if (e.code != 'same_name' || !mounted) {
        _snack(e.message);
        return;
      }
      // Er is al iemand met die naam: waarschijnlijk dezelfde persoon -> samenvoegen
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Samenvoegen?'),
          content: Text(e.message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Nee')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ja, samenvoegen')),
          ],
        ),
      );
      if (ok != true) return;
      final all = _maps((await api.people(all: true))['people']);
      final other = all.where((x) => (x['name'] as String?)?.toLowerCase() == name.trim().toLowerCase()).toList();
      if (other.isNotEmpty) _merge(other.first['id'] as int);
    }
  }

  Future<void> _pickMerge() async {
    final all = _maps((await api.people(all: true))['people']).where((x) => x['id'] != _id).toList();
    if (!mounted) return;
    final pick = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(c).size.height * .6,
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text('Is dit dezelfde persoon als…', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: ListView(children: [
                for (final x in all)
                  ListTile(
                    leading: FaceAvatar(api: api, faceId: x['cover'] as int?),
                    title: Text(x['name'] as String? ?? 'Zonder naam'),
                    trailing: Text('${x['n']}'),
                    onTap: () => Navigator.pop(c, x['id'] as int),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
    if (pick != null) _merge(pick);
  }

  Future<void> _toggleHidden() async {
    final hidden = _p?['hidden'] == true;
    await api.updatePerson(_id, {'hidden': !hidden});
    _snack(hidden ? 'Weer zichtbaar' : 'Verborgen');
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          if (p != null) FaceAvatar(api: api, faceId: p['cover'] as int?, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(p?['name'] as String? ?? 'Persoon zonder naam', overflow: TextOverflow.ellipsis)),
        ]),
        actions: [
          IconButton(tooltip: 'Naam', icon: const Icon(Icons.edit_outlined), onPressed: p == null ? null : _rename),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'merge') _pickMerge();
              if (v == 'hide') _toggleHidden();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'merge', child: Text('Samenvoegen met…')),
              PopupMenuItem(value: 'hide', child: Text(p?['hidden'] == true ? 'Weer tonen' : 'Verbergen')),
            ],
          ),
        ],
      ),
      body: items.isEmpty && _loading
          ? const Center(child: CircularProgressIndicator())
          : DayGrid(
              api: api,
              items: items,
              onRefresh: _reload,
              onEnd: () => WidgetsBinding.instance.addPostFrameCallback((_) => _load()),
              onTap: (i) => Navigator.push(context, MaterialPageRoute(builder: (_) => ViewerScreen(api: api, items: items, index: i)))
                  .then((_) => setState(() {})),
            ),
    );
  }
}

/// Lijstje met gezichten voor het infovenster van de viewer. Tik op een gezicht om de naam te geven of te corrigeren.
class AssetFaces extends StatefulWidget {
  final Api api;
  final int assetId;
  const AssetFaces({super.key, required this.api, required this.assetId});
  @override
  State<AssetFaces> createState() => _AssetFacesState();
}

class _AssetFacesState extends State<AssetFaces> {
  List<Map<String, dynamic>>? _faces;
  String? _state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.api.assetFaces(widget.assetId);
      if (!mounted) return;
      setState(() {
        _faces = _maps(d['faces']).where((f) => f['ignored'] != true).toList();
        _state = d['state'] as String?;
      });
    } catch (_) {
      if (mounted) setState(() => _state = 'off');
    }
  }

  Future<void> _edit(Map<String, dynamic> f) async {
    final person = f['person'] as Map?;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FaceAvatar(api: widget.api, faceId: f['id'] as int, size: 72),
          const SizedBox(height: 8),
          Text(person?['name'] as String? ?? 'Wie is dit?', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Naam geven'), onTap: () => Navigator.pop(c, 'name')),
          if (person != null)
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text("Alle foto's van deze persoon"), onTap: () => Navigator.pop(c, 'open')),
          if (person != null)
            ListTile(
              leading: const Icon(Icons.person_remove_outlined, color: LC.danger),
              title: Text('Is niet ${person['name'] ?? 'deze persoon'}'),
              onTap: () => Navigator.pop(c, 'not'),
            ),
          ListTile(leading: const Icon(Icons.visibility_off_outlined), title: const Text('Negeren'), onTap: () => Navigator.pop(c, 'ignore')),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    final id = f['id'] as int;
    if (action == 'name') {
      final name = await askText(context, 'Wie is dit?', 'Naam (bestaand of nieuw)', person?['name'] as String? ?? '');
      if (name == null || name.trim().isEmpty) return;
      await widget.api.updateFace(id, {'name': name.trim()});
    } else if (action == 'open') {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => PersonScreen(id: person!['id'] as int)));
      return;
    } else if (action == 'not') {
      await widget.api.updateFace(id, {'person_id': null});
    } else if (action == 'ignore') {
      await widget.api.updateFace(id, {'ignored': true});
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_state == 'off' || (_state == null && _faces == null)) return const SizedBox.shrink();
    final hint = TextStyle(fontSize: 12, color: Theme.of(context).hintColor);
    final faces = _faces ?? [];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.face_outlined, size: 22),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Personen', style: hint),
            if (_state == 'pending')
              const Text('Nog niet doorzocht')
            else if (faces.isEmpty)
              const Text('Geen gezichten gevonden')
            else
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final f in faces)
                    ActionChip(
                      avatar: FaceAvatar(api: widget.api, faceId: f['id'] as int, size: 24),
                      label: Text((f['person'] as Map?)?['name'] as String? ?? ((f['person'] == null) ? 'Wie is dit?' : 'Zonder naam')),
                      onPressed: () => _edit(f),
                    ),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}
