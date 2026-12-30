// Thème et composants partagés.
import 'dart:async';
import 'package:flutter/material.dart';
import 'core.dart';
import 'store.dart';

const ink = Color(0xFF17212B), soft = Color(0xFF52606D), paper = Colors.white, ground = Color(0xFFF2F4F5);
const line = Color(0xFFDDE2E6), green = Color(0xFF0E5A47), mint = Color(0xFFE1F0EA), tomato = Color(0xFFC8331F), starColor = Color(0xFFB45309);
const mutedStyle = TextStyle(color: soft, fontSize: 14);
TextStyle display(double size, [FontWeight w = FontWeight.w700]) => TextStyle(fontFamily: 'Display', fontSize: size, fontWeight: w, color: ink, height: 1.15);

final theme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: green).copyWith(primary: green, surface: paper, onSurface: ink, error: tomato),
  scaffoldBackgroundColor: ground,
  inputDecorationTheme: const InputDecorationTheme(filled: true, fillColor: paper, border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
  filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 48))),
  outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: ink)),
  chipTheme: const ChipThemeData(backgroundColor: paper, selectedColor: mint, shape: StadiumBorder(side: BorderSide(color: line))),
);

OverlayEntry? _toast;
Timer? _toastTimer;
void toast(BuildContext context, String message) {
  _toastTimer?.cancel();
  _toast?.remove();
  final entry = OverlayEntry(
      builder: (c) => Positioned(
          left: 16,
          right: 16,
          top: MediaQuery.paddingOf(c).top + 12,
          child: Material(color: ink, borderRadius: BorderRadius.circular(14), child: Padding(padding: const EdgeInsets.all(14), child: Text(message, style: const TextStyle(color: paper))))));
  Overlay.of(context, rootOverlay: true).insert(entry);
  _toast = entry;
  _toastTimer = Timer(const Duration(seconds: 3), () {
    entry.remove();
    _toast = null;
  });
}

/// Feuille modale. Les formulaires ne se ferment pas par un toucher à côté.
Future<T?> sheet<T>(BuildContext context, Widget child, {bool form = false}) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: !form,
    enableDrag: !form,
    backgroundColor: paper,
    builder: (_) => child);

class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: display(23))),
              IconButton(tooltip: 'Fermer', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            for (final w in children) Padding(padding: const EdgeInsets.only(top: 14), child: w),
          ]),
        ),
      );
}

Future<bool> confirm(BuildContext context, String title, String text, String action) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text(title), content: Text(text), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
            ])) ??
    false;

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 44});
  final String name;
  final double size;
  static const _colors = [green, Color(0xFF2456B8), Color(0xFF8A3AB0), Color(0xFFB03A5B), Color(0xFF8A5300)];
  @override
  Widget build(BuildContext context) => CircleAvatar(
      radius: size / 2,
      backgroundColor: _colors[name.runes.fold(0, (s, c) => s + c) % _colors.length],
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(), style: TextStyle(fontFamily: 'Display', color: paper, fontSize: size * .4, fontWeight: FontWeight.w700)));
}

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key});
  final int value;
  @override
  Widget build(BuildContext context) => Semantics(
      label: '$value sur 5', excludeSemantics: true, child: Text('${'★' * value}${'☆' * (5 - value)}', style: const TextStyle(color: starColor, fontSize: 19, letterSpacing: 2)));
}

class StarInput extends StatelessWidget {
  const StarInput({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var n = 1; n <= 5; n++)
          IconButton(key: ValueKey('star$n'), tooltip: '$n sur 5', iconSize: 38, onPressed: () => onChanged(n), color: n <= value ? starColor : soft, icon: Icon(n <= value ? Icons.star_rounded : Icons.star_outline_rounded))
      ]);
}

class Badge56 extends StatelessWidget {
  const Badge56(this.emoji, {super.key});
  final String emoji;
  @override
  Widget build(BuildContext context) => Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(16)),
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(emoji, style: const TextStyle(fontSize: 24))));
}

String comma(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

String summary(Spot s, [double? km]) => [
      s.reviews.isEmpty ? 'Pas encore noté' : '★ ${comma(s.average)} (${s.reviews.length})',
      '€' * s.price,
      if (km != null) '${comma(km)} km',
    ].join('   ');

class SpotTile extends StatelessWidget {
  const SpotTile(this.store, this.spot, {super.key, this.km, required this.onTap});
  final Store store;
  final Spot spot;
  final double? km;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Badge56(store.placeEmoji(spot)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(spot.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(summary(spot, km), maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                  Text(spot.address.isEmpty ? 'Adresse non renseignée' : spot.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                ]),
              ),
            ]),
          ),
        ),
      );
}
