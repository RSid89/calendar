import 'dart:async';

import 'package:calendar_core/calendar_core.dart';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'server.dart';
import 'tv_store.dart';
import 'wall_calendar.dart';
import 'weather_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await TvStore.load();
  // Keep the screen on, or let the Streamer's screensaver come on over the
  // calendar; chosen in the phone app.
  void applyScreen() =>
      WakelockPlus.toggle(enable: store.data.keepAwake).catchError((_) {});
  applyScreen();
  store.addListener(applyScreen);
  final server = CalendarServer(store, webFiles: await _loadWebFiles());
  await server.start();
  // Announce the TV so the phone app can find it without typing an address.
  unawaited(nsd
      .register(const nsd.Service(
          name: 'Calendar App TV',
          type: calendarServiceType,
          port: calendarPort))
      .then<void>((_) {},
          onError: (Object e) => debugPrint('mDNS registration failed: $e')));
  runApp(CalendarApp(
      store: store, server: server, weather: WeatherService(store)));
}

/// The phone app's web version, bundled into this app as a zip.
Future<Map<String, List<int>>> _loadWebFiles() async {
  try {
    final data = await rootBundle.load('assets/web.zip');
    final zip = ZipDecoder().decodeBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    return {
      for (final f in zip.files)
        if (f.isFile) f.name.replaceFirst(RegExp(r'^\./'), ''): f.content,
    };
  } catch (e) {
    debugPrint('no web version bundled: $e');
    return const {};
  }
}

class CalendarApp extends StatelessWidget {
  const CalendarApp(
      {super.key,
      required this.store,
      required this.server,
      required this.weather});
  final TvStore store;
  final CalendarServer server;
  final WeatherService weather;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Calendar App',
        debugShowCheckedModeBanner: false,
        home: CalendarScreen(store: store, server: server, weather: weather),
      );
}

/// Shows the current month. Left/right on the remote flips months; OK jumps
/// back to today, and after two idle minutes it returns to today by itself.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen(
      {super.key,
      required this.store,
      required this.server,
      required this.weather});
  final TvStore store;
  final CalendarServer server;
  final WeatherService weather;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _now = DateTime.now();
  int _monthOffset = 0;
  Timer? _tick, _idle;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      final n = DateTime.now();
      if (n.minute != _now.minute) setState(() => _now = n);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _idle?.cancel();
    super.dispose();
  }

  void _showMonth(int offset) {
    setState(() => _monthOffset = offset);
    _idle?.cancel();
    if (offset != 0) {
      _idle = Timer(const Duration(minutes: 2), () => _showMonth(0));
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight) {
      _showMonth(_monthOffset + 1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _showMonth(_monthOffset - 1);
    } else if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter) {
      _showMonth(0);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final month = DateTime(_now.year, _now.month + _monthOffset, 1);
    return Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: ListenableBuilder(
          listenable: Listenable.merge(
              [widget.store, widget.weather, widget.server.pairingCode]),
          builder: (context, _) {
            final data = widget.store.data;
            final code = widget.server.pairingCode.value;
            return Stack(children: [
              Positioned.fill(
                child: WallCalendar(
                  month: month,
                  now: _now,
                  events: data.events,
                  notes: data.notes,
                  weather: widget.weather.forecast.days,
                  current: widget.weather.forecast.current,
                  emptyHint: widget.store.phones.isEmpty
                      ? 'Open Calendar App on your phone to add events and notes.'
                      : null,
                ),
              ),
              if (code != null) PairingOverlay(code: code),
            ]);
          },
        ),
      ),
    );
  }
}
