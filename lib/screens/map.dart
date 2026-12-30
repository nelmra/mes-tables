import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../core.dart';
import '../store.dart';
import '../ui.dart';
import 'forms.dart';
import 'place.dart';

const paris = LatLng(48.8566, 2.3522);

TileLayer tiles() => TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.nassim.resto');
const noRotate = InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate);
const osmCredit = ColoredBox(color: Color(0xCCFFFFFF), child: Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 11))));

class MapScreen extends StatefulWidget {
  const MapScreen(this.store, {super.key, required this.locate, required this.onAdd});
  final Store store;
  final bool locate;
  final VoidCallback onAdd;
  @override
  State<MapScreen> createState() => MapScreenState();
}

class MapScreenState extends State<MapScreen> {
  final controller = MapController();
  bool ready = false;
  String? filter;

  LatLng get center => ready ? controller.camera.center : paris;
  void go(double lat, double lng) {
    if (ready) controller.move(LatLng(lat, lng), 16);
  }

  @override
  void initState() {
    super.initState();
    if (widget.locate) locate(silent: true);
  }

  Future<void> locate({bool silent = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw Exception('service');
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) throw Exception('refus');
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(timeLimit: Duration(seconds: 15)));
      if (!mounted) return;
      widget.store.setHere(pos.latitude, pos.longitude);
      go(pos.latitude, pos.longitude);
    } catch (_) {
      if (!silent && mounted) toast(context, 'Position indisponible : vérifie Réglages > Confidentialité > Service de localisation');
    }
  }

  Marker _pin(Store s, Spot p) => Marker(
        point: LatLng(p.lat, p.lng),
        width: 96,
        height: 48,
        child: Center(
          child: GestureDetector(
            onTap: () => showPlace(context, s, p.key),
            child: Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(22), border: Border.all(color: p.own != null ? green : const Color(0xFF2456B8), width: 3)),
              child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(s.placeEmoji(p), style: const TextStyle(fontSize: 19)))),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final spots = s.spots;
    final names = {for (final p in spots) ...p.tags}.toList();
    if (!names.contains(filter)) filter = null;
    final shown = spots.where((p) => filter == null || p.tags.contains(filter)).toList();
    final ranked = rank(shown, Query(), s.here).take(15).toList();
    return Stack(children: [
      FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter: paris,
          initialZoom: 13,
          interactionOptions: noRotate,
          onMapReady: () {
            ready = true;
            if (s.here != null) go(s.here!.$1, s.here!.$2);
          },
          onLongPress: (_, point) => addPlaceAt(context, s, point),
        ),
        children: [
          tiles(),
          MarkerLayer(markers: [
            for (final p in shown) _pin(s, p),
            if (s.here != null)
              Marker(point: LatLng(s.here!.$1, s.here!.$2), width: 20, height: 20, child: Container(decoration: BoxDecoration(color: tomato, shape: BoxShape.circle, border: Border.all(color: paper, width: 3)))),
          ]),
        ],
      ),
      SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Material(
              color: paper,
              elevation: 3,
              borderRadius: BorderRadius.circular(26),
              child: InkWell(
                borderRadius: BorderRadius.circular(26),
                onTap: widget.onAdd,
                child: const SizedBox(height: 52, child: Row(children: [SizedBox(width: 18), Icon(Icons.search, color: soft), SizedBox(width: 10), Text('Ajouter un restaurant', style: TextStyle(color: soft))])),
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(4), children: [
              for (final n in names)
                Padding(padding: const EdgeInsets.only(left: 8), child: FilterChip(label: Text(s.label(n)), selected: filter == n, onSelected: (v) => setState(() => filter = v ? n : null))),
            ]),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.end, children: [
              osmCredit,
              FloatingActionButton(heroTag: 'locate', backgroundColor: paper, foregroundColor: ink, tooltip: 'Me localiser', onPressed: locate, child: const Icon(Icons.my_location)),
            ]),
          ),
          if (ranked.isNotEmpty)
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                itemCount: ranked.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => SizedBox(
                    width: MediaQuery.sizeOf(context).width * .8, child: SpotTile(s, ranked[i].spot, km: ranked[i].km, onTap: () => showPlace(context, s, ranked[i].spot.key))),
              ),
            ),
        ]),
      ),
    ]);
  }
}
