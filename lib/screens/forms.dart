// Ajout / modification d'une adresse, placement sur la carte, gestion des tags.
import 'dart:async';
import 'package:characters/characters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core.dart';
import '../services.dart';
import '../store.dart';
import '../ui.dart';
import 'map.dart';

class Draft {
  Draft({this.place});
  final Place? place; // adresse modifiée
  String name = '', address = '', text = '';
  double? lat, lng;
  bool fromSuggestion = false;
  int price = 2, stars = 0;
  List<String> tags = [];
}

/// Recherche puis formulaire. Retourne l'adresse enregistrée.
Future<Place?> addPlace(BuildContext context, Store store, LatLng near) async {
  final d = await sheet<Draft>(context, _SearchSheet(near), form: true);
  if (d == null || !context.mounted) return null;
  return editPlace(context, store, d);
}

Future<Place?> addPlaceAt(BuildContext context, Store store, LatLng point) async {
  final d = Draft()
    ..lat = point.latitude
    ..lng = point.longitude;
  await _reverse(d);
  if (!context.mounted) return null;
  return editPlace(context, store, d);
}

Future<Place?> editExisting(BuildContext context, Store store, Place p) => editPlace(
    context,
    store,
    Draft(place: p)
      ..name = p.name
      ..address = p.address
      ..lat = p.lat
      ..lng = p.lng
      ..price = p.price
      ..tags = [...p.tags]);

Future<void> _reverse(Draft d) async {
  if (d.address.isNotEmpty) return;
  try {
    final r = await Photon.reverse(d.lat!, d.lng!);
    if (r.isNotEmpty) d.address = r.first.address;
  } catch (_) {}
}

Future<Place?> editPlace(BuildContext context, Store store, Draft d) async {
  while (context.mounted) {
    final r = await sheet<Object>(context, _PlaceForm(store, d), form: true);
    if (r is Place) return r;
    if (r != 'pick' || !context.mounted) return null;
    final start = d.lat == null ? paris : LatLng(d.lat!, d.lng!);
    final point = await Navigator.push<LatLng>(context, MaterialPageRoute(builder: (_) => _PickPage(start)));
    if (point != null) {
      d.lat = point.latitude;
      d.lng = point.longitude;
      d.fromSuggestion = false;
      await _reverse(d);
    }
  }
  return null;
}

class _Suggestions extends StatefulWidget {
  const _Suggestions({required this.query, required this.near, required this.foodOnly, required this.onPick});
  final String query;
  final LatLng near;
  final bool foodOnly;
  final ValueChanged<Suggestion> onPick;
  @override
  State<_Suggestions> createState() => _SuggestionsState();
}

class _SuggestionsState extends State<_Suggestions> {
  Timer? timer;
  int seq = 0;
  List<Suggestion> results = [];
  String message = '';

  @override
  void didUpdateWidget(_Suggestions old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _schedule();
  }

  void _schedule() {
    timer?.cancel();
    final q = widget.query.trim(), mine = ++seq;
    results = [];
    message = '';
    if (q.length < 3) return;
    timer = Timer(const Duration(milliseconds: 450), () async {
      var res = <Suggestion>[];
      var msg = '';
      try {
        res = await Photon.search(q, (widget.near.latitude, widget.near.longitude), foodOnly: widget.foodOnly);
        if (res.isEmpty) msg = 'Aucune suggestion.';
      } catch (_) {
        msg = 'Suggestions indisponibles (réseau). La saisie manuelle reste possible.';
      }
      if (mounted && mine == seq) {
        setState(() {
          results = res;
          message = msg;
        });
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (message.isNotEmpty) Text(message, style: mutedStyle),
        for (final r in results)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.place_outlined),
            title: Text(r.name.isEmpty ? r.address : r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(r.address, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () {
              timer?.cancel();
              seq++;
              setState(() => results = []);
              widget.onPick(r);
            },
          ),
      ]);
}

class _SearchSheet extends StatefulWidget {
  const _SearchSheet(this.near);
  final LatLng near;
  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  String q = '';
  @override
  Widget build(BuildContext context) => SheetBody(title: 'Ajouter une adresse', children: [
        TextField(
            key: const ValueKey('search'),
            autofocus: true,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Nom du restaurant', hintText: 'Au moins 3 lettres'),
            onChanged: (v) => setState(() => q = v)),
        _Suggestions(
            query: q,
            near: widget.near,
            foodOnly: true,
            onPick: (r) => Navigator.pop(
                context,
                Draft()
                  ..name = r.name
                  ..address = r.address
                  ..lat = r.lat
                  ..lng = r.lng
                  ..fromSuggestion = true)),
        FilledButton.tonalIcon(onPressed: () => Navigator.pop(context, Draft()..name = q.trim()), icon: const Icon(Icons.edit), label: const Text('Introuvable ? Saisir à la main')),
        const Text('Suggestions issues d’OpenStreetMap (recherche Photon).', style: mutedStyle),
      ]);
}

class _PlaceForm extends StatefulWidget {
  const _PlaceForm(this.store, this.draft);
  final Store store;
  final Draft draft;
  @override
  State<_PlaceForm> createState() => _PlaceFormState();
}

class _PlaceFormState extends State<_PlaceForm> {
  late final d = widget.draft;
  late final name = TextEditingController(text: d.name);
  late final address = TextEditingController(text: d.address);
  late final text = TextEditingController(text: d.text);
  String addressQuery = '';

  @override
  void dispose() {
    name.dispose();
    address.dispose();
    text.dispose();
    super.dispose();
  }

  void save() {
    final s = widget.store;
    d.name = name.text.trim();
    d.address = address.text.trim();
    d.text = text.text.trim();
    if (d.name.isEmpty || d.address.isEmpty) return toast(context, 'Nom et adresse sont obligatoires');
    if (d.lat == null) return toast(context, 'Indique la position : adresse suggérée ou « Placer »');
    if (d.text.isNotEmpty && d.stars == 0) return toast(context, 'Ajoute une note pour publier ton avis');
    var p = d.place;
    if (p == null) {
      p = Place(id: s.newId(), name: d.name, lat: d.lat!, lng: d.lng!);
      s.places.add(p);
      if (d.stars > 0) p.reviews.add(Review(author: s.me, stars: d.stars, text: d.text, date: DateTime.now().millisecondsSinceEpoch, mine: true));
    }
    p
      ..name = d.name
      ..address = d.address
      ..lat = d.lat!
      ..lng = d.lng!
      ..price = d.price
      ..tags = [...d.tags];
    s.commit();
    Navigator.pop(context, p);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        d.tags.removeWhere((t) => !s.tags.any((x) => x.name == t));
        return SheetBody(title: d.place == null ? 'Nouvelle adresse' : 'Modifier', children: [
          TextField(key: const ValueKey('name'), controller: name, maxLength: 80, decoration: const InputDecoration(labelText: 'Nom', counterText: ''), onChanged: (v) => d.name = v),
          TextField(
              key: const ValueKey('address'),
              controller: address,
              maxLength: 200,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Adresse', hintText: 'Numéro, rue, ville', counterText: ''),
              onChanged: (v) => setState(() {
                    d.address = v;
                    addressQuery = v;
                    // Une position venue d'une suggestion ne vaut plus si l'adresse change.
                    if (d.fromSuggestion) {
                      d.lat = d.lng = null;
                      d.fromSuggestion = false;
                    }
                  })),
          _Suggestions(
              query: addressQuery,
              near: d.lat == null ? paris : LatLng(d.lat!, d.lng!),
              foodOnly: false,
              onPick: (r) => setState(() {
                    d.address = address.text = r.address.isEmpty ? r.name : r.address;
                    d.lat = r.lat;
                    d.lng = r.lng;
                    d.fromSuggestion = true;
                    addressQuery = '';
                  })),
          Row(children: [
            Expanded(child: Text(d.lat == null ? 'Position manquante : choisis une adresse suggérée ou « Placer ».' : 'Position enregistrée.', style: mutedStyle)),
            OutlinedButton.icon(onPressed: () => Navigator.pop(context, 'pick'), icon: const Icon(Icons.place_outlined), label: const Text('Placer')),
          ]),
          SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [for (var n = 1; n <= 4; n++) ButtonSegment(value: n, label: Text('€' * n))],
              selected: {d.price},
              onSelectionChanged: (v) => setState(() => d.price = v.first)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final g in s.tags)
              FilterChip(label: Text(s.label(g.name)), selected: d.tags.contains(g.name), onSelected: (v) => setState(() => v ? d.tags.add(g.name) : d.tags.remove(g.name))),
            ActionChip(avatar: const Icon(Icons.tune, size: 18), label: const Text('Gérer les tags'), onPressed: () => sheet(context, TagManager(s))),
          ]),
          if (d.place == null) ...[
            const Text('Ta note (facultatif)', style: TextStyle(fontWeight: FontWeight.w600)),
            StarInput(value: d.stars, onChanged: (n) => setState(() => d.stars = n)),
            TextField(controller: text, maxLength: 600, maxLines: 3, decoration: const InputDecoration(hintText: 'Ton avis', counterText: ''), onChanged: (v) => d.text = v),
          ],
          FilledButton(key: const ValueKey('save'), onPressed: save, child: const Text('Enregistrer')),
        ]);
      },
    );
  }
}

class _PickPage extends StatefulWidget {
  const _PickPage(this.start);
  final LatLng start;
  @override
  State<_PickPage> createState() => _PickPageState();
}

class _PickPageState extends State<_PickPage> {
  final controller = MapController();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Placer le restaurant')),
        body: Stack(children: [
          FlutterMap(mapController: controller, options: MapOptions(initialCenter: widget.start, initialZoom: 16, interactionOptions: noRotate), children: [tiles()]),
          // La pointe de l'icône tombe au centre de la carte.
          const IgnorePointer(child: Center(child: Padding(padding: EdgeInsets.only(bottom: 44), child: Icon(Icons.location_pin, color: tomato, size: 48)))),
          const Positioned(left: 8, top: 8, child: osmCredit),
        ]),
        bottomNavigationBar: SafeArea(
            child: Padding(padding: const EdgeInsets.all(12), child: FilledButton(onPressed: () => Navigator.pop(context, controller.camera.center), child: const Text('Valider la position')))),
      );
}

class TagList extends StatelessWidget {
  const TagList(this.store, {super.key});
  final Store store;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(onPressed: () => sheet(context, _TagForm(store, null), form: true), icon: const Icon(Icons.add), label: const Text('Créer un tag')),
        for (final g in store.tags)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Badge56(g.emojis.join()),
            title: Text(g.name),
            subtitle: Text('${g.kind}, ${store.places.where((p) => p.tags.contains(g.name)).length} adresse(s)'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Modifier ${g.name}', icon: const Icon(Icons.edit_outlined), onPressed: () => sheet(context, _TagForm(store, g), form: true)),
              IconButton(
                  tooltip: 'Supprimer ${g.name}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context, 'Supprimer le tag ?', '${g.name} sera retiré de tes adresses.', 'Supprimer')) store.deleteTag(g);
                  }),
            ]),
          ),
      ]);
}

class TagManager extends StatelessWidget {
  const TagManager(this.store, {super.key});
  final Store store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (context, _) => SheetBody(title: 'Mes tags', children: [TagList(store)]));
}

const _emojiChoices = '🍝 🍕 🍣 🍜 🥟 🍛 🧆 🍲 🥖 🍔 🌮 🥗 🥩 🍗 🐟 🦐 🥞 🥐 🍰 🍦 ☕ 🍵 🍷 🍸 🍻 🥤 ❤️ 👨‍👩‍👧 👫 🎉 💼 🌿 🌱 🔥 ⭐ 💎 💸 🪙 🌅 🌃 ⛱️ 🌍 🎶 🤫 ⚡ 👶 🐶 ♿ 🇮🇹 🇯🇵 🇫🇷 🇲🇦 🇱🇧 🇮🇳 🇹🇭 🇨🇳 🇲🇽 🇰🇷 🇻🇳 🇬🇷 🇹🇷 🏷️';

class _TagForm extends StatefulWidget {
  const _TagForm(this.store, this.tag);
  final Store store;
  final Tag? tag;
  @override
  State<_TagForm> createState() => _TagFormState();
}

class _TagFormState extends State<_TagForm> {
  late final name = TextEditingController(text: widget.tag?.name);
  late String kind = widget.tag?.kind ?? 'autre';
  late final List<String> emojis = [...?widget.tag?.emojis];

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void toggle(String e) {
    if (!emojis.contains(e) && emojis.length >= 3) return toast(context, '3 emojis maximum');
    setState(() => emojis.contains(e) ? emojis.remove(e) : emojis.add(e));
  }

  void save() {
    final n = name.text.trim();
    if (n.isEmpty) return toast(context, 'Donne un nom au tag');
    if (emojis.isEmpty) return toast(context, 'Choisis au moins un emoji');
    if (widget.store.tags.any((t) => t != widget.tag && norm(t.name) == norm(n))) return toast(context, 'Ce tag existe déjà');
    widget.store.saveTag(widget.tag, n, kind, [...emojis]);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SheetBody(title: widget.tag == null ? 'Nouveau tag' : 'Modifier le tag', children: [
        TextField(controller: name, maxLength: 30, decoration: const InputDecoration(labelText: 'Nom', counterText: '')),
        SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [for (final k in ['cuisine', 'cadre', 'autre']) ButtonSegment(value: k, label: Text(k))],
            selected: {kind},
            onSelectionChanged: (v) => setState(() => kind = v.first)),
        Text('Emojis (1 à 3) : ${emojis.isEmpty ? 'aucun' : emojis.join(' ')}', style: const TextStyle(fontWeight: FontWeight.w600)),
        SizedBox(
          height: 200,
          child: GridView.extent(maxCrossAxisExtent: 56, children: [
            for (final e in {...emojis, ..._emojiChoices.split(' ')})
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => toggle(e),
                child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: emojis.contains(e) ? mint : null, borderRadius: BorderRadius.circular(12), border: emojis.contains(e) ? Border.all(color: green, width: 2) : null),
                    child: Text(e, style: const TextStyle(fontSize: 24))),
              ),
          ]),
        ),
        TextField(
            decoration: const InputDecoration(labelText: 'Autre emoji (clavier), puis Entrée'),
            onSubmitted: (v) {
              final e = v.trim().characters.take(1).toString();
              if (!isEmoji(e)) return toast(context, 'Ce n’est pas un emoji');
              if (!emojis.contains(e)) toggle(e);
            }),
        FilledButton(onPressed: save, child: const Text('Enregistrer le tag')),
      ]);
}
