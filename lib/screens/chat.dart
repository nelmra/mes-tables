import 'package:flutter/material.dart';
import '../core.dart';
import '../services.dart';
import '../store.dart';
import '../ui.dart';
import 'place.dart';

class _Msg {
  _Msg(this.text, {this.mine = false, this.picks = const []});
  final String text;
  final bool mine;
  final List<Ranked> picks;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen(this.store, {super.key});
  final Store store;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final messages = [_Msg('Dis-moi ce que tu cherches : je regarde ta carte et celles que tu suis.')];
  bool busy = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> ask(String q) async {
    final s = widget.store;
    q = q.trim();
    if (q.isEmpty || busy) return;
    setState(() {
      busy = true;
      input.clear();
      messages.add(_Msg(q, mine: true));
    });
    final cands = rank(s.spots, parseQuery(q, s.tags), s.here).take(30).toList();
    var answer = _Msg('Aucune adresse de tes cartes ne correspond.');
    if (cands.isNotEmpty) {
      answer = _Msg(s.here != null ? 'Les mieux placés selon tes tags, les avis et la distance.' : 'Les mieux placés selon tes tags et les avis (position inconnue).', picks: cands.take(3).toList());
      if (s.key.isNotEmpty) {
        try {
          final (text, picks) = await askGemini(s.key, s.model, q, cands);
          answer = _Msg(text, picks: picks);
        } catch (e) {
          answer = _Msg('IA indisponible. Voici le classement local.', picks: answer.picks);
        }
      }
    }
    if (!mounted) return;
    setState(() {
      messages.add(answer);
      busy = false;
    });
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: ListView(reverse: true, padding: const EdgeInsets.all(16), children: [
            if (busy) const Padding(padding: EdgeInsets.all(8), child: Text('Je regarde tes cartes…', style: mutedStyle)),
            for (final m in messages.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: m.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                  Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .85),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(color: m.mine ? green : paper, borderRadius: BorderRadius.circular(20)),
                      child: Text(m.text, style: TextStyle(color: m.mine ? paper : ink))),
                  for (final x in m.picks)
                    Padding(padding: const EdgeInsets.only(top: 8), child: SpotTile(widget.store, x.spot, km: x.km, onTap: () => showPlace(context, widget.store, x.spot.key))),
                ]),
              ),
          ]),
        ),
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final h in ['Italien en couple', 'Pas cher entre amis', 'En famille à pied']) Padding(padding: const EdgeInsets.only(right: 8), child: ActionChip(label: Text(h), onPressed: () => ask(h))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(children: [
            Expanded(
                child: TextField(
                    key: const ValueKey('ask'), controller: input, textInputAction: TextInputAction.send, onSubmitted: ask, decoration: const InputDecoration(hintText: 'Italien ce soir avec ma femme'))),
            const SizedBox(width: 8),
            IconButton.filled(tooltip: 'Envoyer', onPressed: () => ask(input.text), icon: const Icon(Icons.send)),
          ]),
        ),
      ]);
}
