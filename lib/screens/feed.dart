// Fil des avis (réseau).
import 'package:flutter/material.dart';
import '../core.dart';
import '../store.dart';
import '../ui.dart';
import 'follow.dart';
import 'place.dart';

const _months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
String _when(int ms) {
  if (ms == 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.day} ${_months[d.month - 1]}';
}

class FeedScreen extends StatefulWidget {
  const FeedScreen(this.store, {super.key, required this.onAdd});
  final Store store;
  final VoidCallback onAdd;
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  String? person;

  void choose(List<Spot> spots) {
    if (spots.isEmpty) return widget.onAdd();
    sheet(
        context,
        SheetBody(title: 'Noter quel restaurant ?', children: [
          for (final p in spots)
            SpotTile(widget.store, p, onTap: () {
              final nav = Navigator.of(context);
              nav.pop();
              writeReview(context, widget.store, p);
            }),
          OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onAdd();
              },
              icon: const Icon(Icons.add),
              label: const Text('Un autre restaurant')),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final spots = s.spots;
    final posts = [
      for (final p in spots)
        for (final r in p.reviews) (spot: p, review: r, who: r.mine ? s.me : r.author, id: '${p.key}|${r.mine ? 'me' : r.author}')
    ].where((x) => person == null || x.who == person).toList()
      ..sort((a, b) => b.review.date - a.review.date);
    final people = [s.me, for (final f in s.follows) f.name];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Avis', style: display(30, FontWeight.w800)),
      SizedBox(
        height: 100,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final n in people) _Person(name: n, selected: person == n, onTap: () => setState(() => person = person == n ? null : n)),
          _Person(name: '+', label: 'Suivre', onTap: () => follow(context, s)),
        ]),
      ),
      FilledButton.icon(onPressed: () => choose(spots), icon: const Icon(Icons.edit), label: const Text('Écrire un avis')),
      if (posts.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('Aucun avis pour l’instant. Note un restaurant ou suis un proche.', textAlign: TextAlign.center, style: mutedStyle)),
      for (final x in posts)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ReviewCard(
            author: x.who,
            review: x.review,
            subtitle: _when(x.review.date),
            below: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SpotTile(s, x.spot, onTap: () => showPlace(context, s, x.spot.key)),
              Wrap(spacing: 8, children: [
                TextButton.icon(
                    onPressed: () {
                      s.likes.contains(x.id) ? s.likes.remove(x.id) : s.likes.add(x.id);
                      s.commit();
                    },
                    icon: Icon(s.likes.contains(x.id) ? Icons.favorite : Icons.favorite_border, color: s.likes.contains(x.id) ? tomato : soft),
                    label: const Text('J’aime')),
                if (x.spot.own == null)
                  TextButton.icon(
                      onPressed: () {
                        s.ensureOwn(x.spot);
                        s.commit();
                        toast(context, 'Ajoutée à ta carte');
                      },
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Garder')),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.name, this.label, this.selected = false, required this.onTap});
  final String name;
  final String? label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 76,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: selected ? green : Colors.transparent)),
                child: Avatar(name, size: 56)),
            Text(label ?? name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
          ]),
        ),
      );
}
