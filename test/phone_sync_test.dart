import 'dart:io';

import 'package:calendar_app_phone/store.dart';
import 'package:calendar_app_tv/server.dart';
import 'package:calendar_app_tv/tv_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phone app against the real TV server, including the TV going away.
void main() {

  test('pairs, syncs, queues while the TV is off, catches up later', () async {
    SharedPreferences.setMockInitialValues({});
    final tvStore = await TvStore.load();
    var server = CalendarServer(tvStore);
    await server.start(port: 0, address: InternetAddress.loopbackIPv4);
    final port = server.port;

    final phone = await PhoneStore.load();
    expect(phone.link, Link.notPaired);
    phone.addNote('Typed before pairing');

    final client = await phone.startPairing('127.0.0.1', port: port);
    await phone.finishPairing(client, server.pairingCode.value!);
    expect(phone.link, Link.connected);
    expect(tvStore.data.notes.map((n) => n.text), ['Typed before pairing']);

    phone.addEvent(title: 'Recital', date: DateTime(2026, 12, 3));
    await phone.sync();
    expect(tvStore.data.events.single.title, 'Recital');

    // TV turned off.
    await server.stop();
    phone.addNote('Milk');
    await phone.sync();
    expect(phone.link, Link.offline);
    expect(phone.pending.length, 1);
    expect(phone.notes.map((n) => n.text), contains('Milk')); // still visible

    // TV back on (same address): the queued change arrives.
    server = CalendarServer(tvStore);
    await server.start(port: port, address: InternetAddress.loopbackIPv4);
    await phone.sync();
    expect(phone.link, Link.connected);
    expect(phone.pending, isEmpty);
    expect(tvStore.data.notes.map((n) => n.text), ['Typed before pairing', 'Milk']);

    // A change made on the TV side (e.g. by another phone) reaches this phone.
    await tvStore.apply([
      {'op': 'setNoteDone', 'id': tvStore.data.notes.last.id, 'done': true}
    ]);
    await phone.sync();
    expect(phone.notes.last.done, isTrue);
    await server.stop();
  });
}
