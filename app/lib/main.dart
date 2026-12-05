import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import 'app_services.dart';
import 'history.dart';
import 'screens/history_tab.dart';
import 'screens/scan_tab.dart';
import 'settings.dart';
import 'theme.dart';
import 'widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await Settings.load();
  runApp(
    AdvisorApp(
      app: AppServices(settings: settings, history: HistoryStore(settings.prefs)),
    ),
  );
}

class AdvisorApp extends StatelessWidget {
  const AdvisorApp({super.key, required this.app});

  final AppServices app;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Strawberry Disease Advisor',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    // Laptops in a demo: let the mouse and trackpad drag lists like a finger.
    scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
    // Mobile only: a phone-width column on any screen.
    builder: (context, child) => PhoneFrame(child: child!),
    home: HomeShell(app: app),
  );
}

/// Two tabs: Scan (photo in) and History (past scans).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.app});

  final AppServices app;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _tab,
      children: [
        ScanTab(app: widget.app),
        HistoryTab(app: widget.app, onScan: () => setState(() => _tab = 0)),
      ],
    ),
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: C.line)),
      ),
      child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.center_focus_strong_outlined),
            selectedIcon: Icon(Icons.center_focus_strong),
            label: 'Scan',
          ),
          NavigationDestination(icon: Icon(Icons.history_rounded), label: 'History'),
        ],
      ),
    ),
  );
}
