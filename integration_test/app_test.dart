// Lance l'application sur un simulateur iOS et capture les écrans.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mes_tables/main.dart';
import 'package:mes_tables/store.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('parcours', (t) async {
    final store = Store()..demo((48.8566, 2.3522));
    await t.pumpWidget(MesTablesApp(store, locate: false));
    Future<void> wait([int s = 2]) async {
      for (var i = 0; i < s * 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> shot(String name) async {
      await wait();
      await binding.takeScreenshot(name);
    }

    Future<void> tap(Finder f) async {
      await t.tap(f);
      await wait(1);
    }

    await wait(5);
    await shot('1-carte');
    await tap(find.text('Ajouter'));
    await tap(find.text('Introuvable ? Saisir à la main'));
    await t.enterText(find.byKey(const ValueKey('name')), 'Cantine Maison');
    FocusManager.instance.primaryFocus?.unfocus();
    await shot('2-formulaire');
    await tap(find.byTooltip('Fermer'));
    await tap(find.text('Avis'));
    await shot('3-avis');
    await tap(find.text('Chat IA'));
    await tap(find.text('Italien en couple'));
    await shot('4-chat');
    await tap(find.text('DÉMO Trattoria Fictive'));
    await shot('5-fiche');
    await tap(find.byTooltip('Fermer'));
    await tap(find.text('Profil'));
    await tap(find.text('Mes tags'));
    await shot('6-tags');
    await tap(find.byTooltip('Modifier italien'));
    await shot('7-tag');
    expect(t.takeException(), isNull);
  });
}
