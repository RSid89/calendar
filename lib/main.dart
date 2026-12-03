import 'dart:async';

import 'package:flutter/material.dart';

import 'calendar_page.dart';
import 'maintenance_page.dart';
import 'notes_page.dart';
import 'store.dart';
import 'tv_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await PhoneStore.load();
  runApp(CalendarPhoneApp(store: store));
  unawaited(store.sync().then((_) => store.syncGoogle()));
}

const brandBlue = Color(0xFF2F8FDB);

class CalendarPhoneApp extends StatelessWidget {
  const CalendarPhoneApp({super.key, required this.store, this.initialTab});
  final PhoneStore store;
  final int? initialTab;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Calendar App',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: brandBlue, useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: brandBlue,
            brightness: Brightness.dark,
            useMaterial3: true),
        home: HomeShell(store: store, initialTab: initialTab),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store, this.initialTab});
  final PhoneStore store;
  final int? initialTab;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late int _tab = widget.initialTab ?? (widget.store.paired ? 0 : 3);
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPolling();
  }

  // While the app is open, pick up changes made on other phones.
  void _startPolling() {
    _poll?.cancel();
    var n = 0;
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      widget.store.sync();
      if (++n % 15 == 0)
        widget.store.syncGoogle(); // Google Tasks every 5 minutes
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.store.sync().then((_) => widget.store.syncGoogle());
      _startPolling();
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final (color, label) = switch (store.link) {
          Link.connected => (Colors.green, store.tvName),
          Link.connecting => (Colors.amber, 'Connecting…'),
          Link.offline => (
              Colors.orange,
              store.pending.isEmpty
                  ? 'TV offline'
                  : '${store.pending.length} waiting for TV'
            ),
          Link.notPaired => (Colors.grey, 'Not paired'),
        };
        return Scaffold(
          appBar: AppBar(
            title: const Text('Calendar App'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: ActionChip(
                  avatar: Icon(Icons.circle, size: 10, color: color),
                  label: Text(label),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _tab = 3),
                ),
              ),
            ],
          ),
          body: Column(children: [
            if (!store.paired && _tab != 3)
              MaterialBanner(
                content: const Text(
                    'Pair with your TV so what you add shows up there.'),
                leading: const Icon(Icons.tv),
                actions: [
                  TextButton(
                      onPressed: () => setState(() => _tab = 3),
                      child: const Text('Pair now')),
                ],
              ),
            Expanded(
              child: switch (_tab) {
                0 => CalendarPage(store: store),
                1 => NotesPage(store: store),
                2 => MaintenancePage(store: store),
                _ => TvPage(store: store),
              },
            ),
          ]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: 'Calendar'),
              NavigationDestination(
                  icon: Icon(Icons.checklist_outlined),
                  selectedIcon: Icon(Icons.checklist),
                  label: 'Notes'),
              NavigationDestination(
                  icon: Icon(Icons.build_outlined),
                  selectedIcon: Icon(Icons.build),
                  label: 'Maintenance'),
              NavigationDestination(
                  icon: Icon(Icons.tv_outlined),
                  selectedIcon: Icon(Icons.tv),
                  label: 'TV'),
            ],
          ),
        );
      },
    );
  }
}
