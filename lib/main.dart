import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db.dart';
import 'l10n.dart';
import 'pages/home_page.dart';
import 'pages/products_page.dart';
import 'pages/schedule_page.dart';
import 'pages/settings_page.dart';
import 'theme.dart';
import 'updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadPrefs();
  AppDb.I.refreshCats();
  await _seedRecipes();
  runApp(const ShizaiApp());
}

/// Sekali saja: memasukkan resep awal (mode gabung, data lama tidak disentuh).
Future<void> _seedRecipes() async {
  const key = 'seed_recipes_v2'; // v2: nama resep romaji + nama Jepang
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(key) ?? false) return;
    final raw = await rootBundle.loadString('assets/seed/resep_awal.json');
    final data = jsonDecode(raw) as Map;
    final old = (data['replaces'] as List?)?.cast<String>() ?? <String>[];
    await AppDb.I.removeSeedRecipes(old);
    await AppDb.I.importAll(data, replace: false);
    await prefs.setBool(key, true);
  } catch (_) {
    // Gagal tidak menghalangi app; resep bisa diimpor manual dari Pengaturan.
  }
}

class ShizaiApp extends StatefulWidget {
  const ShizaiApp({super.key});
  @override
  State<ShizaiApp> createState() => _ShizaiAppState();
}

class _ShizaiAppState extends State<ShizaiApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    themeTick.value++;
  }

  bool get _dark {
    final m = themeModeNotifier.value;
    return m == 'dark' ||
        (m == 'system' &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([langNotifier, themeModeNotifier, themeTick]),
      builder: (context, _) {
        final dark = _dark;
        C.dark = dark;
        return MaterialApp(
          title: 'キロクマップ',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark),
          locale: Locale(langNotifier.value),
          supportedLocales: const [Locale('id'), Locale('en'), Locale('ja')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // Batasi pembesaran font sistem agar layout tidak pecah di HP berlayar kecil.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                  textScaler: mq.textScaler
                      .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.2)),
              child: child!,
            );
          },
          home: const Shell(),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _pc = PageController();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => maybeAutoCheck(context));
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    setState(() => _index = i);
    _pc.animateToPage(i,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([langNotifier, themeModeNotifier, themeTick]),
      builder: (context, _) {
        // Kunci berubah saat bahasa/tema berganti, sehingga semua tab dibangun ulang.
        final k = '${langNotifier.value}-${C.dark}';
        return PopScope(
          canPop: _index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _goTo(0);
          },
          child: Scaffold(
            body: PageView(
              controller: _pc,
              onPageChanged: (i) => setState(() => _index = i),
              children: [
                _KeepAlive(key: ValueKey('h$k'), child: const HomePage()),
                _KeepAlive(key: ValueKey('p$k'), child: const ProductsPage()),
                _KeepAlive(key: ValueKey('s$k'), child: const SchedulePage()),
                _KeepAlive(key: ValueKey('t$k'), child: const SettingsPage()),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _goTo,
              destinations: [
                NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home),
                    label: tr('tab_home')),
                NavigationDestination(
                    icon: const Icon(Icons.inventory_2_outlined),
                    selectedIcon: const Icon(Icons.inventory_2),
                    label: tr('tab_products')),
                NavigationDestination(
                    icon: const Icon(Icons.calendar_month_outlined),
                    selectedIcon: const Icon(Icons.calendar_month),
                    label: tr('tab_schedule')),
                NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: const Icon(Icons.settings),
                    label: tr('tab_settings')),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Menjaga halaman tab tetap hidup saat digeser (state & scroll tidak hilang).
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({super.key, required this.child});
  final Widget child;
  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
