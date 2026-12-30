import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'store.dart';
import 'ui.dart';
import 'screens/chat.dart';
import 'screens/feed.dart';
import 'screens/forms.dart';
import 'screens/map.dart';
import 'screens/me.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  final store = Store(File('${dir.path}/mes_tables.json'));
  await store.load();
  runApp(MesTablesApp(store));
}

class MesTablesApp extends StatelessWidget {
  const MesTablesApp(this.store, {super.key, this.locate = true});
  final Store store;
  final bool locate;
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'Mes Tables', debugShowCheckedModeBanner: false, theme: theme, home: Home(store, locate: locate));
}

class Home extends StatefulWidget {
  const Home(this.store, {super.key, required this.locate});
  final Store store;
  final bool locate;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  final mapKey = GlobalKey<MapScreenState>();

  Future<void> add() async {
    final saved = await addPlace(context, widget.store, mapKey.currentState!.center);
    if (saved == null || !mounted) return;
    setState(() => tab = 0);
    mapKey.currentState!.go(saved.lat, saved.lng);
    toast(context, widget.store.saveFailed ? 'Sauvegarde impossible' : 'Adresse enregistrée');
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => IndexedStack(index: tab, children: [
          MapScreen(store, key: mapKey, locate: widget.locate, onAdd: add),
          SafeArea(child: FeedScreen(store, onAdd: add)),
          SafeArea(child: ChatScreen(store)),
          SafeArea(child: MeScreen(store)),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: paper,
        indicatorColor: mint,
        selectedIndex: tab < 2 ? tab : tab + 1,
        onDestinationSelected: (i) => i == 2 ? add() : setState(() => tab = i < 2 ? i : i - 1),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Carte'),
          NavigationDestination(icon: Icon(Icons.article_outlined), label: 'Avis'),
          NavigationDestination(icon: CircleAvatar(backgroundColor: green, child: Icon(Icons.add, color: paper)), label: 'Ajouter'),
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: 'Chat IA'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
        ],
      ),
    );
  }
}
