import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'pages/products_page.dart';
import 'pages/schedule_page.dart';
import 'pages/settings_page.dart';
import 'db.dart';
import 'theme.dart';
import 'updater.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppDb.I.refreshCats();
  runApp(const ShizaiApp());
}

class ShizaiApp extends StatelessWidget {
  const ShizaiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'キロクマップ',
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
  final _pc = PageController();
  int _index = 0;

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
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => maybeAutoCheck(context));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(0);
      },
      child: Scaffold(
        body: PageView(
          controller: _pc,
          onPageChanged: (i) => setState(() => _index = i),
          children: const [
            _KeepAlive(child: HomePage()),
            _KeepAlive(child: ProductsPage()),
            _KeepAlive(child: SchedulePage()),
            _KeepAlive(child: SettingsPage()),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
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
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Jadwal'),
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

/// Menjaga halaman tab tetap hidup saat digeser (state & scroll tidak hilang).
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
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