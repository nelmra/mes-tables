// Fiche d'un restaurant et avis.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core.dart';
import '../store.dart';
import '../ui.dart';
import 'forms.dart';

Future<void> showPlace(BuildContext context, Store store, String key) => sheet(context, _PlaceSheet(store, key));

Future<void> writeReview(BuildContext context, Store store, Spot spot) => sheet(context, _ReviewSheet(store, spot), form: true);

class _PlaceSheet extends StatelessWidget {
  const _PlaceSheet(this.store, this.spotKey);
  final Store store;
  final String spotKey;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final s = store.spot(spotKey);
          if (s == null) return const SheetBody(title: 'Adresse retirée', children: []);
          final n = s.reviews.length;
          final reviews = [...s.reviews]..sort((a, b) => b.date - a.date);
          return SheetBody(title: s.name, children: [
            Text(s.address.isEmpty ? 'Adresse non renseignée' : s.address, style: mutedStyle),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final t in s.tags) Chip(label: Text(store.label(t))), Chip(label: Text('€' * s.price))]),
            if (n == 0)
              const Text('Personne n’a encore noté cette adresse.')
            else
              Row(children: [
                Column(children: [Text(comma(s.average), style: display(46, FontWeight.w800)), Text('$n avis', style: mutedStyle)]),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(children: [
                    for (var v = 5; v >= 1; v--)
                      Row(children: [
                        SizedBox(width: 16, child: Text('$v', style: const TextStyle(fontSize: 12))),
                        Expanded(child: LinearProgressIndicator(value: s.reviews.where((r) => r.stars == v).length / n, color: starColor, backgroundColor: line, minHeight: 8)),
                      ]),
                  ]),
                ),
              ]),
            FilledButton.icon(onPressed: () => writeReview(context, store, s), icon: const Icon(Icons.star_outline), label: Text(s.reviews.any((r) => r.mine) ? 'Modifier mon avis' : 'Écrire un avis')),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '${s.name} ${s.address.isEmpty ? '${s.lat},${s.lng}' : s.address}'}), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.navigation_outlined),
                  label: const Text('Google Maps')),
              if (s.own == null)
                FilledButton.tonalIcon(
                    onPressed: () {
                      store.ensureOwn(s);
                      store.commit();
                      toast(context, 'Ajoutée à ta carte');
                    },
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: const Text('Ajouter à ma carte'))
              else ...[
                OutlinedButton.icon(onPressed: () => editExisting(context, store, s.own!), icon: const Icon(Icons.edit_outlined), label: const Text('Modifier')),
                OutlinedButton.icon(
                    onPressed: () async {
                      if (!await confirm(context, 'Retirer cette adresse ?', '${s.name} et ton avis seront supprimés.', 'Retirer') || !context.mounted) return;
                      Navigator.pop(context);
                      store.removePlace(s.key);
                    },
                    icon: const Icon(Icons.delete_outline, color: tomato),
                    label: const Text('Retirer', style: TextStyle(color: tomato))),
              ],
            ]),
            Text('Sur la carte de ${s.owners.join(', ')}', style: mutedStyle),
            for (final r in reviews) ReviewCard(author: r.mine ? store.me : r.author, review: r),
          ]);
        },
      );
}

class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.author, required this.review, this.subtitle, this.below});
  final String author;
  final Review review;
  final String? subtitle;
  final Widget? below;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(22), border: Border.all(color: line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(author),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(author, style: const TextStyle(fontWeight: FontWeight.w700)), if (subtitle != null) Text(subtitle!, style: mutedStyle)])),
            Stars(review.stars),
          ]),
          if (review.text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(review.text)),
          if (below != null) Padding(padding: const EdgeInsets.only(top: 10), child: below),
        ]),
      );
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet(this.store, this.spot);
  final Store store;
  final Spot spot;
  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late final Review? old = widget.spot.own?.reviews.where((r) => r.mine).firstOrNull;
  late int stars = old?.stars ?? 0;
  late final text = TextEditingController(text: old?.text);

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetBody(title: 'Ton avis', children: [
        Text(widget.spot.name, style: display(18)),
        StarInput(value: stars, onChanged: (n) => setState(() => stars = n)),
        TextField(controller: text, maxLength: 600, maxLines: 5, decoration: const InputDecoration(hintText: 'Plats, ambiance, service, prix', counterText: '')),
        FilledButton(
            onPressed: () {
              if (stars == 0) return toast(context, 'Choisis une note de 1 à 5');
              widget.store.review(widget.spot, stars, text.text.trim());
              toast(context, 'Avis publié');
              Navigator.pop(context);
            },
            child: const Text('Publier l’avis')),
      ]);
}
