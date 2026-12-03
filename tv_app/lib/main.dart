import 'dart:async';

import 'package:calendar_core/calendar_core.dart';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'server.dart';
import 'subscription_service.dart';
import 'tv_store.dart';
import 'calendar_screen.dart';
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
  SubscriptionService(store);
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
        home: CalendarScreen(
            store: store, weather: weather, pairingCode: server.pairingCode),
      );
}
