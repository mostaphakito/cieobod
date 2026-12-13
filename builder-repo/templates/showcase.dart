import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'config.dart';

late Map<String, dynamic> cfg;

Color hexColor(dynamic h, Color fallback) {
  try {
    final s = h.toString().replaceFirst('#', '');
    return Color(int.parse('FF$s', radix: 16));
  } catch (_) {
    return fallback;
  }
}

String s(dynamic v) => (v ?? '').toString();

const Map<String, IconData> kIcons = {
  'home': Icons.home,
  'info': Icons.info,
  'star': Icons.star,
  'phone': Icons.phone,
  'mail': Icons.mail,
  'location': Icons.location_on,
  'list': Icons.list,
  'person': Icons.person,
  'shop': Icons.storefront,
  'book': Icons.menu_book,
  'settings': Icons.settings,
  'favorite': Icons.favorite,
};

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  cfg = jsonDecode(utf8.decode(base64Decode(kConfigB64))) as Map<String, dynamic>;
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = hexColor(cfg['primary_color'], Colors.blue);
    final mode = cfg['theme_mode'] == 'dark'
        ? ThemeMode.dark
        : (cfg['theme_mode'] == 'system' ? ThemeMode.system : ThemeMode.light);
    final isAr = (cfg['language'] ?? 'ar') == 'ar';
    ThemeData mk(Brightness b) => ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: b),
        );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: s(cfg['app_name']),
      locale: Locale(isAr ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: mk(Brightness.light),
      darkTheme: mk(Brightness.dark),
      themeMode: mode,
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;

  List<Map<String, dynamic>> get pages =>
      ((cfg['pages'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  Widget _block(Map<String, dynamic> b, Color primary) {
    final radius = cfg['corner_style'] == 'sharp' ? 4.0 : 16.0;
    switch (b['type']) {
      case 'heading':
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(
            s(b['text']).isNotEmpty ? s(b['text']) : s(b['title']),
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primary),
          ),
        );
      case 'text':
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Text(s(b['text']), style: const TextStyle(fontSize: 16, height: 1.5)),
        );
      case 'card':
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
          child: ListTile(
            leading: Icon(kIcons[s(b['icon'])] ?? Icons.star, color: primary),
            title: Text(s(b['title'])),
            subtitle: Text(s(b['text'])),
          ),
        );
      case 'list':
        final items = ((b['items'] as List?) ?? []).map((e) => e.toString()).toList();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final it in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text('• $it', style: const TextStyle(fontSize: 16, height: 1.4)),
                ),
            ],
          ),
        );
      default:
        return const Divider();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = hexColor(cfg['primary_color'], Colors.blue);
    final pg = pages;
    final cur = pg[index.clamp(0, pg.length - 1)];
    final blocks = ((cur['blocks'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    return Scaffold(
      appBar: AppBar(title: Text(s(cfg['app_name']))),
      body: ListView(
        children: [
          if (index == 0 && s(cfg['tagline']).isNotEmpty)
            Container(
              width: double.infinity,
              color: primary,
              padding: const EdgeInsets.all(20),
              child: Text(
                s(cfg['tagline']),
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
          for (final b in blocks) _block(b, primary),
          const SizedBox(height: 24),
        ],
      ),
      bottomNavigationBar: pg.length > 1
          ? NavigationBar(
              selectedIndex: index.clamp(0, pg.length - 1),
              onDestinationSelected: (i) => setState(() {
                index = i;
              }),
              destinations: [
                for (final p in pg)
                  NavigationDestination(
                    icon: Icon(kIcons[s(p['icon'])] ?? Icons.info),
                    label: s(p['title']),
                  ),
              ],
            )
          : null,
    );
  }
}
