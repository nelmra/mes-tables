// Logique pure : modèles, analyse de la demande, classement, import.
import 'dart:math';

const _from = 'àâäáãçéèêëíìîïñóòôöõúùûüýÿ';
const _to = 'aaaaaceeeeiiiinooooouuuuyy';

String norm(String s) {
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = _from.indexOf(c);
    b.write(i < 0 ? c : _to[i]);
  }
  return b.toString().trim();
}

String _cut(Object? v, int n) {
  final s = '${v ?? ''}';
  return s.length > n ? String.fromCharCodes(s.runes.take(n)) : s;
}

List<Object?> _list(Object? v) => v is List ? v : const [];

final _emoji = RegExp(r'\p{Extended_Pictographic}|\p{Regional_Indicator}', unicode: true);
bool isEmoji(String s) => s.length <= 16 && _emoji.hasMatch(s);

class Tag {
  Tag(this.id, this.name, this.emojis, this.kind, [this.syn = '']);
  String id, name, kind, syn;
  List<String> emojis;
  Map<String, Object?> toJson() => {'id': id, 'name': name, 'emojis': emojis, 'kind': kind, 'syn': syn};
  static Tag fromJson(Map j) => Tag(
        _cut(j['id'], 20),
        _cut(j['name'], 30),
        _list(j['emojis']).map((e) => '$e').where(isEmoji).take(3).toList(),
        const ['cuisine', 'cadre'].contains(j['kind']) ? j['kind'] as String : 'autre',
        _cut(j['syn'], 200),
      );
}

List<Tag> defaultTags() => [
      Tag('it', 'italien', ['🍝'], 'cuisine', r'itali|trattoria|pates|pasta'),
      Tag('pz', 'pizza', ['🍕'], 'cuisine', r'pizz'),
      Tag('jp', 'japonais', ['🍣'], 'cuisine', r'japon|sushi|ramen'),
      Tag('cn', 'chinois', ['🥟'], 'cuisine'),
      Tag('th', 'thaï', ['🍜'], 'cuisine'),
      Tag('in', 'indien', ['🍛'], 'cuisine'),
      Tag('lb', 'libanais', ['🧆'], 'cuisine'),
      Tag('ma', 'marocain', ['🇲🇦', '🍲'], 'cuisine', r'tajine|couscous'),
      Tag('fr', 'français', ['🥖'], 'cuisine', r'bistro|brasserie'),
      Tag('bg', 'burger', ['🍔'], 'cuisine'),
      Tag('mx', 'mexicain', ['🌮'], 'cuisine', r'taco'),
      Tag('cp', 'couple', ['❤️'], 'cadre', r'femme|mari\b|copine|copain\b|cheri|amoureu|tete a tete|romantique'),
      Tag('am', 'amis', ['🍻'], 'cadre', r'potes?\b|collegues'),
      Tag('fa', 'famille', ['👨‍👩‍👧'], 'cadre', r'enfants?\b|parents'),
    ];

class Review {
  Review({required this.author, required this.stars, this.text = '', this.date = 0, this.mine = false});
  String author, text;
  int stars, date;
  bool mine;
  Map<String, Object?> toJson() => {'author': author, 'stars': stars, 'text': text, 'date': date, if (mine) 'mine': true};
}

class Place {
  Place({this.id = '', required this.name, this.address = '', required this.lat, required this.lng, this.price = 2, List<String>? tags, List<Review>? reviews})
      : tags = tags ?? [],
        reviews = reviews ?? [];
  String id, name, address;
  double lat, lng;
  int price;
  List<String> tags;
  List<Review> reviews;
  String get key => '${norm(name)}|${lat.toStringAsFixed(3)}|${lng.toStringAsFixed(3)}';
  Map<String, Object?> toJson() =>
      {'id': id, 'name': name, 'address': address, 'lat': lat, 'lng': lng, 'price': price, 'tags': tags, 'reviews': [for (final r in reviews) r.toJson()]};

  /// Retourne null si la donnée est inexploitable. [trusted] : données locales.
  static Place? fromJson(Object? j, {bool trusted = false}) {
    if (j is! Map) return null;
    final lat = j['lat'], lng = j['lng'], name = _cut(j['name'], 80);
    if (name.isEmpty || lat is! num || lng is! num || lat.abs() > 90 || lng.abs() > 180) return null;
    return Place(
      id: _cut(j['id'], 40),
      name: name,
      address: _cut(j['address'], 200),
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      price: const [1, 2, 3, 4].contains(j['price']) ? j['price'] as int : 2,
      tags: _list(j['tags']).take(20).map((t) => _cut(t, 30)).toList(),
      reviews: [
        for (final r in _list(j['reviews']).take(50))
          if (r is Map && const [1, 2, 3, 4, 5].contains(r['stars']))
            Review(
              author: _cut(r['author'], 40),
              stars: r['stars'] as int,
              text: _cut(r['text'], 600),
              date: r['date'] is num ? (r['date'] as num).toInt() : 0,
              mine: trusted && r['mine'] == true,
            ),
      ],
    );
  }
}

class Follow {
  Follow(this.name, this.tags, this.places);
  String name;
  List<Tag> tags;
  List<Place> places;
  Map<String, Object?> toJson() => {'name': name, 'tags': [for (final t in tags) t.toJson()], 'places': [for (final p in places) p.toJson()]};

  /// Toute carte importée est une donnée non fiable.
  static Follow fromJson(Object? j) {
    if (j is! Map || j['name'] is! String || j['places'] is! List) throw const FormatException('carte');
    return Follow(
      _cut(j['name'], 40),
      [for (final t in _list(j['tags']).take(200)) if (t is Map && t['name'] != null) Tag.fromJson(t)..syn = ''],
      _list(j['places']).take(20000).map(Place.fromJson).whereType<Place>().toList(),
    );
  }
}

/// Une adresse fusionnée : la mienne et celles des abonnements.
class Spot {
  Spot(Place p, this.own)
      : key = p.key,
        name = p.name,
        address = p.address,
        lat = p.lat,
        lng = p.lng,
        price = p.price;
  final String key, name;
  String address;
  final double lat, lng;
  final int price;
  final Place? own;
  final List<String> owners = [], tags = [];
  final List<Review> reviews = [];
  double get average => reviews.isEmpty ? 0 : reviews.fold(0, (s, r) => s + r.stars) / reviews.length;
}

class Query {
  List<String> cuisines = [], wishes = [];
  int? maxPrice;
  double? maxKm;
}

Query parseQuery(String text, List<Tag> tags) {
  final t = norm(text);
  bool has(String re) => RegExp('\\b(?:$re)').hasMatch(t);
  final q = Query();
  for (final g in tags) {
    final name = RegExp.escape(norm(g.name)) + (g.kind == 'cadre' ? r's?\b' : '');
    if (has(name) || (g.syn.isNotEmpty && has(g.syn))) (g.kind == 'cuisine' ? q.cuisines : q.wishes).add(g.name);
  }
  if (has('pas (trop )?cher|petit budget|economique|bon marche')) {
    q.maxPrice = 1;
  } else if (has('raisonnable|budget moyen')) {
    q.maxPrice = 2;
  }
  if (has('a pied|tout pres|proche')) q.maxKm = 2;
  final km = RegExp(r'(\d+)\s*km').firstMatch(t);
  if (km != null) q.maxKm = double.parse(km[1]!);
  return q;
}

double distKm(double lat1, double lng1, double lat2, double lng2) {
  const r = pi / 180;
  final x = (lng2 - lng1) * r * cos((lat1 + lat2) * r / 2), y = (lat2 - lat1) * r;
  return 6371 * sqrt(x * x + y * y);
}

/// Moyenne bayésienne : un seul 5/5 ne bat pas dix avis à 4,6.
double score5(List<Review> reviews) => (reviews.fold(0.0, (s, r) => s + r.stars) + 3.5 * 3) / (reviews.length + 3);

class Ranked {
  Ranked(this.spot, this.km, this.score);
  final Spot spot;
  final double? km;
  final double score;
}

List<Ranked> rank(List<Spot> spots, Query q, (double, double)? here) {
  const italian = ['italien', 'pizza'];
  bool match(List<String> tags, String c) => tags.contains(c) || (italian.contains(c) && tags.any(italian.contains));
  final out = <Ranked>[];
  for (final p in spots) {
    final km = here == null ? null : distKm(here.$1, here.$2, p.lat, p.lng);
    if (q.cuisines.isNotEmpty && !q.cuisines.any((c) => match(p.tags, c))) continue;
    if (q.maxPrice != null && p.price > q.maxPrice!) continue;
    if (q.maxKm != null && km != null && km > q.maxKm!) continue;
    out.add(Ranked(p, km, score5(p.reviews) * 2 + q.wishes.where(p.tags.contains).length * 3 - (km == null ? 0 : min(km, 20) * 0.4)));
  }
  return out..sort((a, b) => b.score.compareTo(a.score));
}
