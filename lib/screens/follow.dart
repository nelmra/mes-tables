// Suivre et partager, par copier-coller tant qu'il n'y a pas de serveur.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../core.dart';
import '../store.dart';
import '../ui.dart';
import 'map.dart';

void share(BuildContext context, Store store) {
  final box = context.findRenderObject() as RenderBox?;
  SharePlus.instance.share(ShareParams(text: store.export(), sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size));
}

Future<void> follow(BuildContext context, Store store) => sheet(context, _FollowSheet(store), form: true);

class _FollowSheet extends StatefulWidget {
  const _FollowSheet(this.store);
  final Store store;
  @override
  State<_FollowSheet> createState() => _FollowSheetState();
}

class _FollowSheetState extends State<_FollowSheet> {
  final text = TextEditingController();

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void add() {
    final Follow f;
    try {
      f = Follow.fromJson(jsonDecode(text.text));
    } catch (_) {
      return toast(context, 'Texte non reconnu : recopie la carte en entier');
    }
    if (f.name == widget.store.me) return toast(context, 'Ce pseudo est le tien : ton proche doit changer le sien');
    widget.store.addFollow(f);
    toast(context, 'Abonnement ajouté');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SheetBody(title: 'Suivre un proche', children: [
        const Text('Demande-lui « Partager ma carte », puis colle le texte reçu. La mise à jour automatique nécessite un serveur, absent de cette version.', style: mutedStyle),
        TextField(controller: text, maxLines: 5, decoration: const InputDecoration(hintText: 'Carte reçue')),
        FilledButton(onPressed: add, child: const Text('Suivre')),
        OutlinedButton(
            onPressed: () {
              widget.store.demo(widget.store.here ?? (paris.latitude, paris.longitude));
              toast(context, 'Profils fictifs ajoutés');
              Navigator.pop(context);
            },
            child: const Text('Charger 2 profils fictifs de démo')),
      ]);
}
