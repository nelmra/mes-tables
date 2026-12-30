// Données de l'application, enregistrées dans un fichier JSON local.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'core.dart';

class Store extends ChangeNotifier {
  Store([this.file]);
  final File? file;
  String me = 'Moi', key = '', model = 'gemini-3.5-flash-lite';
  List<Place> places = [];
  List<Follow> follows = [];
  List<Tag> tags = defaultTags();
  Set<String> likes = {};
  (double, double)? here;
  bool saveFailed = false;
  int _seq = 0;

  String newId() => '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}-${_seq++}';

  Future<void> load() async {
    final f = file;
    if (f == null || !await f.exists()) return;
    try {
      final j = jsonDecode(await f.readAsString()) as Map;
      me = j['me']['name'] as String;
      key = j['key'] as String? ?? '';
      model = j['model'] as String? ?? model;
      places = (j['me']['places'] as List).map((p) => Place.fromJson(p, trusted: true)).whereType<Place>().toList();
      follows = (j['follows'] as List).map(Follow.fromJson).toList();
      tags = (j['tags'] as List).map((t) => Tag.fromJson(t as Map)).toList();
      likes = {...(j['likes'] as List).cast<String>()};
    } catch (e) {
      // Fichier illisible : on le garde de côté au lieu de l'écraser.
      await f.copy('${f.path}.illisible');
    }
  }

  Map<String, Object?> toJson() => {
        'v': 2,
        'me': {'name': me, 'places': [for (final p in places) p.toJson()]},
        'follows': [for (final x in follows) x.toJson()],
        'tags': [for (final t in tags) t.toJson()],
        'likes': likes.toList(),
        'key': key,
        'model': model,
      };

  /// À appeler après toute modification.
  void commit() {
    final f = file;
    if (f != null) {
      try {
        final tmp = File('${f.path}.tmp')..writeAsStringSync(jsonEncode(toJson()), flush: true);
        tmp.renameSync(f.path);
        saveFailed = false;
      } catch (e) {
        saveFailed = true;
      }
    }
    notifyListeners();
  }

  void setHere(double lat, double lng) {
    here = (lat, lng);
    notifyListeners();
  }

  Tag? tag(String name) {
    for (final t in [...tags, for (final f in follows) ...f.tags]) {
      if (t.name == name) return t;
    }
    return null;
  }

  String emo(String name) => tag(name)?.emojis.join() ?? '';
  String label(String name) => '${emo(name)} $name'.trim();
  String placeEmoji(Spot s) => s.tags.map(emo).firstWhere((e) => e.isNotEmpty, orElse: () => '🍽️');

  List<Spot> get spots {
    final m = <String, Spot>{};
    void add(String owner, Place p, bool mine) {
      final s = m.putIfAbsent(p.key, () => Spot(p, mine ? p : null));
      s.owners.add(owner);
      s.reviews.addAll(p.reviews);
      for (final t in p.tags) {
        if (!s.tags.contains(t)) s.tags.add(t);
      }
      if (s.address.isEmpty) s.address = p.address;
    }

    for (final p in places) {
      add(me, p, true);
    }
    for (final f in follows) {
      for (final p in f.places) {
        add(f.name, p, false);
      }
    }
    return m.values.toList();
  }

  Spot? spot(String key) {
    for (final s in spots) {
      if (s.key == key) return s;
    }
    return null;
  }

  Place ensureOwn(Spot s) {
    for (final p in places) {
      if (p.key == s.key) return p;
    }
    final p = Place(id: newId(), name: s.name, address: s.address, lat: s.lat, lng: s.lng, price: s.price, tags: [...s.tags]);
    places.add(p);
    return p;
  }

  void review(Spot s, int stars, String text) {
    final p = ensureOwn(s);
    p.reviews.removeWhere((r) => r.mine);
    p.reviews.add(Review(author: me, stars: stars, text: text, date: DateTime.now().millisecondsSinceEpoch, mine: true));
    commit();
  }

  void removePlace(String key) {
    places.removeWhere((p) => p.key == key);
    commit();
  }

  void renameMe(String name) {
    me = name;
    for (final p in places) {
      for (final r in p.reviews) {
        if (r.mine) r.author = name;
      }
    }
    commit();
  }

  void saveTag(Tag? old, String name, String kind, List<String> emojis) {
    if (old == null) {
      tags.add(Tag(newId(), name, emojis, kind));
    } else {
      for (final p in places) {
        p.tags = [for (final t in p.tags) t == old.name ? name : t];
      }
      old
        ..name = name
        ..kind = kind
        ..emojis = emojis;
    }
    commit();
  }

  void deleteTag(Tag t) {
    tags.remove(t);
    for (final p in places) {
      p.tags.remove(t.name);
    }
    commit();
  }

  void addFollow(Follow f) {
    follows.removeWhere((x) => x.name == f.name);
    follows.add(f);
    commit();
  }

  void unfollow(Follow f) {
    follows.remove(f);
    commit();
  }

  String export() => jsonEncode({
        'name': me,
        'tags': [for (final t in tags) t.toJson()],
        'places': [
          for (final p in places)
            {...p.toJson(), 'reviews': [for (final r in p.reviews) r.toJson()..remove('mine')]}
        ],
      });

  void demo((double, double) c) {
    final now = DateTime.now().millisecondsSinceEpoch;
    Place mk(String author, String name, double dy, double dx, int price, List<String> t, int n, String text, int hours) => Place(
        name: name,
        address: 'Adresse fictive (démo)',
        lat: c.$1 + dy,
        lng: c.$2 + dx,
        price: price,
        tags: t,
        reviews: [Review(author: author, stars: n, text: text, date: now - hours * 3600000)]);
    addFollow(Follow('Démo A', [], [
      mk('Démo A', 'DÉMO Trattoria Fictive', .004, .003, 2, ['italien', 'couple'], 5, 'Avis fictif : salle calme, idéale à deux. Pâtes fraîches.', 3),
      mk('Démo A', 'DÉMO Sushi Exemple', -.006, .005, 3, ['japonais', 'amis'], 4, 'Avis fictif : poisson très frais, addition salée.', 50),
    ]));
    addFollow(Follow('Démo B', [], [
      mk('Démo B', 'DÉMO Pizza Test', -.003, -.007, 1, ['pizza', 'amis', 'famille'], 3, 'Avis fictif : bruyant mais pas cher.', 20),
      mk('Démo B', 'DÉMO Tajine Modèle', .007, -.004, 2, ['marocain', 'famille'], 5, 'Avis fictif : portions généreuses.', 90),
    ]));
  }
}
