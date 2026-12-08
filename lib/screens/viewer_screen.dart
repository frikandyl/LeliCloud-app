import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../api.dart';
import '../theme.dart';
import 'people_screen.dart' show AssetFaces;

/// Foto's en video's schermvullend bekijken, vegen voor de volgende.
class ViewerScreen extends StatefulWidget {
  final Api api;
  final List<Map<String, dynamic>> items;
  final int index;
  const ViewerScreen({super.key, required this.api, required this.items, required this.index});
  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  late final PageController _pc = PageController(initialPage: widget.index);
  late int _i = widget.index;
  bool _chrome = true;

  Map<String, dynamic> get _a => widget.items[_i];

  Future<void> _toggleFav() async {
    final r = await widget.api.setFavorite(_a['id'] as int, !(_a['fav'] == true));
    setState(() => _a['fav'] = r['fav']);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Naar de prullenbak?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuleren')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Verwijderen')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.api.trash([_a['id'] as int]);
    setState(() {
      widget.items.removeAt(_i);
      if (widget.items.isEmpty) {
        Navigator.pop(context);
      } else if (_i >= widget.items.length) {
        _i = widget.items.length - 1;
      }
    });
  }

  Future<void> _info() async {
    final d = await widget.api.asset(_a['id'] as int);
    if (!mounted) return;
    final place = [d['city'], d['region'], d['country']].whereType<String>().join(', ');
    final taken = parseDate(d['taken_at'] as String?);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_a['mine'] != false) AssetFaces(api: widget.api, assetId: _a['id'] as int),
            _row(Icons.event, 'Datum', taken == null ? '–' : fmtFull.format(taken)),
            _row(Icons.place_outlined, 'Locatie', place.isEmpty ? 'Geen locatie' : place),
            if (d['owner'] != null) _row(Icons.person_outline, 'Van', d['owner'] as String),
            if (d['camera'] != null) _row(Icons.photo_camera_outlined, 'Camera', d['camera'] as String),
            _row(Icons.insert_drive_file_outlined, 'Bestand',
                '${d['name']}\n${d['w'] != null ? '${d['w']} × ${d['h']} · ' : ''}${fmtBytes(d['size'] as num?)}'),
          ]),
        ),
      ),
    );
  }

  Widget _row(IconData i, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
              Text(v),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final mine = _a['mine'] != false;
    final taken = parseDate(_a['taken_at'] as String?);
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: _chrome
          ? AppBar(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              titleTextStyle: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
              title: Text(taken == null ? '' : fmtDay.format(taken)),
              actions: [
                if (mine)
                  IconButton(
                    icon: Icon(_a['fav'] == true ? Icons.favorite : Icons.favorite_border, color: _a['fav'] == true ? LC.fav : null),
                    onPressed: _toggleFav,
                  ),
                IconButton(icon: const Icon(Icons.info_outline), onPressed: _info),
                if (mine) IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
              ],
            )
          : null,
      body: GestureDetector(
        onTap: () => setState(() => _chrome = !_chrome),
        child: PageView.builder(
          controller: _pc,
          itemCount: widget.items.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) {
            final a = widget.items[i];
            final id = a['id'] as int;
            if (a['kind'] == 'video') return _VideoPage(api: widget.api, id: id, active: i == _i);
            return InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.network(
                  widget.api.thumbUrl(id, 'm'),
                  headers: widget.api.authHeaders,
                  fit: BoxFit.contain,
                  loadingBuilder: (c, child, p) => p == null
                      ? child
                      : Stack(alignment: Alignment.center, children: [
                          Image.network(widget.api.thumbUrl(id), headers: widget.api.authHeaders, fit: BoxFit.contain),
                          const CircularProgressIndicator(color: Colors.white),
                        ]),
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  final Api api;
  final int id;
  final bool active;
  const _VideoPage({required this.api, required this.id, required this.active});
  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  VideoPlayerController? _c;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.active) _start();
  }

  @override
  void didUpdateWidget(covariant _VideoPage old) {
    super.didUpdateWidget(old);
    if (widget.active && _c == null) _start();
    if (!widget.active) _c?.pause();
  }

  Future<void> _start() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.api.originalUrl(widget.id)), httpHeaders: widget.api.authHeaders);
    _c = c;
    try {
      await c.initialize();
      await c.setLooping(true);
      await c.play();
    } catch (e) {
      _error = 'Deze video kan niet worden afgespeeld op dit toestel.';
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_error != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: const TextStyle(color: Colors.white70))));
    }
    if (c == null || !c.value.isInitialized) {
      return Stack(alignment: Alignment.center, children: [
        Image.network(widget.api.thumbUrl(widget.id, 'm'), headers: widget.api.authHeaders, fit: BoxFit.contain),
        const CircularProgressIndicator(color: Colors.white),
      ]);
    }
    return Center(
      child: AspectRatio(
        aspectRatio: c.value.aspectRatio,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          VideoPlayer(c),
          GestureDetector(
            onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
            child: AnimatedOpacity(
              opacity: c.value.isPlaying ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: Container(color: Colors.black26, child: const Center(child: Icon(Icons.play_arrow, color: Colors.white, size: 64))),
            ),
          ),
          VideoProgressIndicator(c, allowScrubbing: true, colors: const VideoProgressColors(playedColor: LC.cyan)),
        ]),
      ),
    );
  }
}
