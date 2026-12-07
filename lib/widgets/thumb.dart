import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';

/// Een vierkante preview uit LeliCloud (met inlogsleutel in de header).
class Thumb extends StatelessWidget {
  final Api api;
  final Map<String, dynamic> asset;
  final bool selected;
  final bool selecting;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const Thumb({super.key, required this.api, required this.asset, this.onTap, this.onLongPress, this.selected = false, this.selecting = false});

  @override
  Widget build(BuildContext context) {
    final id = asset['id'] as int;
    final ready = asset['status'] == null || asset['status'] == 'ready';
    final bg = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121D3D) : const Color(0xFFE8ECF5);
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Stack(fit: StackFit.expand, children: [
        Container(color: bg),
        if (ready)
          AnimatedPadding(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.all(selected ? 8 : 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(selected ? 6 : 0),
              child: Image.network(
                api.thumbUrl(id),
                headers: api.authHeaders,
                fit: BoxFit.cover,
                cacheWidth: 360,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: Colors.grey.shade500),
              ),
            ),
          )
        else
          const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))),
        if (asset['kind'] == 'video')
          Positioned(
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(color: LC.navy.withOpacity(.75), borderRadius: BorderRadius.circular(4)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.play_arrow, size: 12, color: Colors.white),
                Text(fmtDur(asset['duration'] as num?), style: const TextStyle(color: Colors.white, fontSize: 10)),
              ]),
            ),
          ),
        if (asset['fav'] == true)
          const Positioned(left: 4, bottom: 4, child: Icon(Icons.favorite, size: 16, color: Colors.white)),
        if (asset['owner'] != null)
          Positioned(
            right: 4,
            top: 4,
            child: CircleAvatar(
              radius: 10,
              backgroundColor: LC.blue,
              child: Text((asset['owner'] as String).substring(0, 1).toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
            ),
          ),
        if (selecting)
          Positioned(
            left: 5,
            top: 5,
            child: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selected ? LC.blue : Colors.white, size: 22, shadows: const [Shadow(blurRadius: 4)]),
          ),
      ]),
    );
  }
}

/// Raster met dagkoppen, voor de tijdlijn en albums.
class DayGrid extends StatelessWidget {
  final Api api;
  final List<Map<String, dynamic>> items;
  final void Function(int index) onTap;
  final void Function(int index)? onLongPress;
  final Set<int> selected;
  final bool selecting;
  final ScrollController? controller;
  final Widget? header;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onEnd;

  const DayGrid({
    super.key,
    required this.api,
    required this.items,
    required this.onTap,
    this.onLongPress,
    this.selected = const {},
    this.selecting = false,
    this.controller,
    this.header,
    this.onRefresh,
    this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    final cols = MediaQuery.of(context).size.width > 700 ? 6 : 4;
    // rijen opbouwen: kop per dag, daarna rijen van [cols] foto's
    final rows = <Object>[];
    String? day;
    var row = <int>[];
    for (var i = 0; i < items.length; i++) {
      final d = (items[i]['taken_at'] as String? ?? '').split(' ').first;
      if (d != day) {
        if (row.isNotEmpty) rows.add(row);
        row = <int>[];
        rows.add(d);
        day = d;
      }
      row.add(i);
      if (row.length == cols) {
        rows.add(row);
        row = <int>[];
      }
    }
    if (row.isNotEmpty) rows.add(row);
    final extra = header == null ? 0 : 1;

    final list = ListView.builder(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: rows.length + extra,
      itemBuilder: (context, idx) {
        if (header != null && idx == 0) return header!;
        final r = rows[idx - extra];
        if (idx > rows.length + extra - 6) onEnd?.call();
        if (r is String) {
          final dt = DateTime.tryParse(r);
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
            child: Text(dt == null ? r : fmtDay.format(dt), style: const TextStyle(fontWeight: FontWeight.w600)),
          );
        }
        final ids = r as List<int>;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(children: [
            for (var c = 0; c < cols; c++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(1.5),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: c < ids.length
                        ? Thumb(
                            api: api,
                            asset: items[ids[c]],
                            selecting: selecting,
                            selected: selected.contains(items[ids[c]]['id']),
                            onTap: () => onTap(ids[c]),
                            onLongPress: onLongPress == null ? null : () => onLongPress!(ids[c]),
                          )
                        : const SizedBox(),
                  ),
                ),
              ),
          ]),
        );
      },
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}
