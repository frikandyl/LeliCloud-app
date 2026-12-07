import 'package:flutter/material.dart';

import '../api.dart';
import '../settings.dart';
import '../widgets/thumb.dart';
import 'albums_screen.dart';
import 'viewer_screen.dart';

/// De tijdlijn: al je foto's per dag, nieuwste bovenaan.
class PhotosScreen extends StatefulWidget {
  /// Kiesmodus: geeft de gekozen ids terug (voor "Foto's toevoegen" aan een album)
  final bool pick;
  final String? pickTitle;
  const PhotosScreen({super.key, this.pick = false, this.pickTitle});
  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends State<PhotosScreen> {
  final Api api = Settings.api();
  final items = <Map<String, dynamic>>[];
  final sel = <int>{};
  String? _next;
  bool _loading = false;
  bool _favorites = false;
  String? _error;

  bool get _selecting => widget.pick || sel.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    if (!reset && _next == null) return;
    setState(() => _loading = true);
    try {
      final r = await api.assets(cursor: reset ? null : _next, favorites: _favorites);
      setState(() {
        if (reset) items.clear();
        items.addAll((r['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        _next = r['next'] as String?;
        _error = null;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(int i) => setState(() {
        final id = items[i]['id'] as int;
        sel.contains(id) ? sel.remove(id) : sel.add(id);
      });

  Future<void> _trashSelected() async {
    final ids = sel.toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${ids.length} naar de prullenbak?'),
        content: const Text('Je kunt ze terugzetten via de prullenbak op de website.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuleren')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Verwijderen')),
        ],
      ),
    );
    if (ok != true) return;
    await api.trash(ids);
    setState(() {
      items.removeWhere((a) => ids.contains(a['id']));
      sel.clear();
    });
  }

  Future<void> _addSelectedToAlbum() async {
    final done = await addToAlbumSheet(context, api, sel.toList());
    if (done == true) setState(sel.clear);
  }

  @override
  Widget build(BuildContext context) {
    final appBar = _selecting
        ? AppBar(
            leading: IconButton(icon: const Icon(Icons.close), onPressed: () => widget.pick ? Navigator.pop(context) : setState(sel.clear)),
            title: Text(widget.pick ? (sel.isEmpty ? widget.pickTitle ?? "Kies foto's" : '${sel.length} gekozen') : '${sel.length} geselecteerd'),
            actions: widget.pick
                ? [
                    TextButton(
                      onPressed: sel.isEmpty ? null : () => Navigator.pop(context, sel.toList()),
                      child: const Text('Toevoegen'),
                    )
                  ]
                : [
                    IconButton(tooltip: 'Aan album', icon: const Icon(Icons.library_add_outlined), onPressed: _addSelectedToAlbum),
                    IconButton(tooltip: 'Verwijderen', icon: const Icon(Icons.delete_outline), onPressed: _trashSelected),
                  ],
          )
        : AppBar(
            title: Text(_favorites ? 'Favorieten' : "Foto's"),
            actions: [
              IconButton(
                tooltip: _favorites ? "Alle foto's" : 'Alleen favorieten',
                icon: Icon(_favorites ? Icons.favorite : Icons.favorite_border),
                onPressed: () {
                  setState(() => _favorites = !_favorites);
                  _load(reset: true);
                },
              ),
            ],
          );

    Widget body;
    if (items.isEmpty && _loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(children: [
          const SizedBox(height: 120),
          Icon(_error != null ? Icons.cloud_off : Icons.photo_outlined, size: 56, color: Theme.of(context).hintColor),
          const SizedBox(height: 12),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _error ?? (_favorites ? 'Nog geen favorieten.' : "Nog geen foto's. Zet de back-up aan, of upload via de website."),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ]),
      );
    } else {
      body = DayGrid(
        api: api,
        items: items,
        selecting: _selecting,
        selected: sel,
        onRefresh: () => _load(reset: true),
        onEnd: () => WidgetsBinding.instance.addPostFrameCallback((_) => _load()),
        onTap: (i) {
          if (_selecting) {
            _toggle(i);
          } else {
            Navigator.push(context, MaterialPageRoute(builder: (_) => ViewerScreen(api: api, items: items, index: i))).then((_) => setState(() {}));
          }
        },
        onLongPress: widget.pick ? null : _toggle,
      );
    }
    return PopScope(
      canPop: widget.pick || sel.isEmpty,
      onPopInvoked: (didPop) {
        if (!didPop) setState(sel.clear);
      },
      child: Scaffold(appBar: appBar, body: body),
    );
  }
}
