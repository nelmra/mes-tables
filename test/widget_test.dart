import 'package:flutter_test/flutter_test.dart';
import 'package:mes_tables/core.dart';
import 'package:mes_tables/store.dart';

void main() {
  final store = Store()..demo((48.8566, 2.3522));

  test('italien en couple : la trattoria en premier', () {
    final r = rank(store.spots, parseQuery('Ce soir un italien avec ma femme', store.tags), (48.8566, 2.3522));
    expect(r.first.spot.name, 'DÉMO Trattoria Fictive');
    expect(r.every((x) => x.spot.tags.any(['italien', 'pizza'].contains)), isTrue);
  });

  test('pas cher', () {
    final r = rank(store.spots, parseQuery('pas trop cher', store.tags), null);
    expect(r.map((x) => x.spot.price).toSet(), {1});
  });

  test('carte importée : données invalides écartées', () {
    final f = Follow.fromJson({
      'name': 'x',
      'tags': [{'name': 'z', 'emojis': ['abc', '🔥']}],
      'places': [
        {'name': 'ok', 'lat': 1, 'lng': 2, 'price': 9, 'reviews': [{'stars': 7}, {'stars': 4, 'mine': true}]},
        {'name': 'sans position'},
      ],
    });
    expect(f.places.length, 1);
    expect(f.places.first.price, 2);
    expect(f.places.first.reviews.single.mine, isFalse);
    expect(f.tags.single.emojis, ['🔥']);
  });

  test('export : relisible et sans marqueur « mine »', () {
    final s = Store();
    s.review(Spot(Place(name: 'A', lat: 1, lng: 2), null), 5, 'bien');
    expect(s.export().contains('"mine"'), isFalse);
    expect(s.places.single.reviews.single.mine, isTrue);
  });

  test('renommer puis supprimer un tag', () {
    final s = Store()..places.add(Place(name: 'A', lat: 1, lng: 2, tags: ['italien']));
    s.saveTag(s.tags.first, 'rital', 'cuisine', ['🍝']);
    expect(s.places.single.tags, ['rital']);
    s.deleteTag(s.tags.first);
    expect(s.places.single.tags, isEmpty);
  });
}
