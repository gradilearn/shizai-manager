import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'pages/products_page.dart';
import 'pages/search_page.dart';
import 'pages/settings_page.dart';
import 'theme.dart';
import 'updater.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShizaiApp());
}

class ShizaiApp extends StatelessWidget {
  const ShizaiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SHIZAI MANAGER',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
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
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => maybeAutoCheck(context));
  }

  void _goto(int i, {String? query}) {
    if (query != null) pendingSearch.value = query;
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
        body: IndexedStack(index: _index, children: [
          HomePage(onGoto: _goto),
          const ProductsPage(),
          const SearchPage(),
          const SettingsPage(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: 'Produk'),
            NavigationDestination(
                icon: Icon(Icons.manage_search_outlined),
                selectedIcon: Icon(Icons.manage_search),
                label: 'Cari Shizai'),
            NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Pengaturan'),
          ],
        ),
      ),
    );
  }
}
