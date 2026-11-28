import 'dart:io';

import 'package:calendar_app_tv/server.dart';
import 'package:calendar_app_tv/tv_store.dart';
import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// End to end: the phone's TvClient pairing with and editing the TV server.
void main() {
  test('phone pairs, adds things, and the TV keeps them', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await TvStore.load();
    final server = CalendarServer(store);
    await server.start(port: 0, address: InternetAddress.loopbackIPv4);
    final phone = TvClient('127.0.0.1', port: server.port);

    expect((await phone.info())['app'], 'calendar-app');
    await expectLater(phone.fetch(), throwsA(isA<TvException>().having((e) => e.unauthorized, 'unauthorized', true)));

    await phone.startPairing();
    final code = server.pairingCode.value!;
    await expectLater(phone.finishPairing('0000', 'Pixel'), throwsA(isA<TvException>()));
    await phone.finishPairing(code, 'Pixel');
    expect(server.pairingCode.value, isNull);
    expect(store.phones.values, ['Pixel']);

    final data = await phone.send([
      Ops.addEvent(CalendarEvent(id: 'e1', date: DateTime(2026, 12, 3), title: 'Recital')),
      Ops.addNote(const NoteItem(id: 'n1', text: 'Milk')),
      Ops.setNoteDone('n1', true),
    ]);
    expect(data.events.single.title, 'Recital');
    expect(store.data.notes.single.done, isTrue);

    // A TV restart reloads what was saved.
    final reloaded = await TvStore.load();
    expect(reloaded.data.events.single.title, 'Recital');
    expect(reloaded.phones.length, 1);
    await server.stop();
  });
}
