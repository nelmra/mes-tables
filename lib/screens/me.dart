// Profil : adresses, tags, abonnements, réglages.
import 'package:flutter/material.dart';
import '../store.dart';
import '../ui.dart';
import 'follow.dart';
import 'forms.dart';
import 'place.dart';

class MeScreen extends StatefulWidget {
  const MeScreen(this.store, {super.key});
  final Store store;
  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  String tab = 'places';

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final mine = s.spots.where((p) => p.own != null).toList();
    final reviews = s.places.fold(0, (n, p) => n + p.reviews.where((r) => r.mine).length);
    Widget stat(int n, String label) => Column(children: [Text('$n', style: display(24)), Text(label)]);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Avatar(s.me, size: 72),
        const SizedBox(width: 12),
        Expanded(child: Text(s.me, style: display(30, FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
        IconButton(tooltip: 'Réglages', icon: const Icon(Icons.settings_outlined), onPressed: () => sheet(context, _Settings(s), form: true)),
      ]),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [stat(mine.length, 'adresses'), stat(reviews, 'avis'), stat(s.follows.length, 'abonnements')]),
      const SizedBox(height: 14),
      SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: 'places', label: Text('Adresses')), ButtonSegment(value: 'tags', label: Text('Mes tags')), ButtonSegment(value: 'follows', label: Text('Suivis'))],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first)),
      const SizedBox(height: 14),
      if (tab == 'places') ...[
        if (mine.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('Ta carte est vide. Touche + pour ajouter ta première adresse.', textAlign: TextAlign.center, style: mutedStyle)),
        for (final p in mine) Padding(padding: const EdgeInsets.only(bottom: 8), child: SpotTile(s, p, onTap: () => showPlace(context, s, p.key))),
      ] else if (tab == 'tags')
        TagList(s)
      else ...[
        if (s.follows.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text('Tu ne suis personne.', textAlign: TextAlign.center, style: mutedStyle)),
        for (final f in s.follows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Avatar(f.name),
            title: Text(f.name),
            subtitle: Text('${f.places.length} adresse(s)'),
            trailing: OutlinedButton(
                onPressed: () async {
                  if (await confirm(context, 'Ne plus suivre ?', '${f.name} et ses adresses disparaîtront.', 'Ne plus suivre')) s.unfollow(f);
                },
                child: const Text('Suivi ✓')),
          ),
        FilledButton.icon(onPressed: () => follow(context, s), icon: const Icon(Icons.add), label: const Text('Suivre un proche')),
        const SizedBox(height: 8),
        Builder(builder: (c) => OutlinedButton.icon(onPressed: () => share(c, s), icon: const Icon(Icons.ios_share), label: const Text('Partager ma carte'))),
      ],
    ]);
  }
}

class _Settings extends StatefulWidget {
  const _Settings(this.store);
  final Store store;
  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  late final name = TextEditingController(text: widget.store.me);
  late final apiKey = TextEditingController(text: widget.store.key);
  late final model = TextEditingController(text: widget.store.model);

  @override
  void dispose() {
    name.dispose();
    apiKey.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetBody(title: 'Réglages', children: [
        TextField(controller: name, maxLength: 40, decoration: const InputDecoration(labelText: 'Mon pseudo', counterText: '')),
        TextField(controller: apiKey, obscureText: true, autocorrect: false, decoration: const InputDecoration(labelText: 'Clé API Gemini (facultative)')),
        TextField(controller: model, autocorrect: false, decoration: const InputDecoration(labelText: 'Modèle Gemini')),
        const Text('Sans clé : classement local. Avec une clé Gemini gratuite, Google peut relire et réutiliser les textes envoyés.', style: mutedStyle),
        FilledButton(
            onPressed: () {
              widget.store
                ..key = apiKey.text.trim()
                ..model = model.text.trim().isEmpty ? 'gemini-3.5-flash-lite' : model.text.trim()
                ..renameMe(name.text.trim().isEmpty ? 'Moi' : name.text.trim());
              toast(context, 'Enregistré');
              Navigator.pop(context);
            },
            child: const Text('Enregistrer')),
      ]);
}
