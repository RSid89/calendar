import 'dart:convert';
import 'dart:io';

import 'package:calendar_app_phone/google_tasks_io.dart';
import 'package:calendar_app_phone/store.dart';
import 'package:calendar_app_tv/server.dart';
import 'package:calendar_app_tv/tv_store.dart';
import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Google Tasks: reads every list (with paging) and ticks tasks off',
      () async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add(
          '${req.method} ${req.url.path}${req.url.queryParameters['pageToken'] == null ? '' : ' p2'}');
      expect(req.headers['Authorization'], 'Bearer T');
      final path = req.url.path;
      if (path == '/tasks/v1/users/@me/lists') {
        return http.Response(
            jsonEncode({
              'items': [
                {'id': 'L1', 'title': "roy.sidnell's list"},
                {'id': 'L2', 'title': 'Garden'},
              ]
            }),
            200);
      }
      if (path == '/tasks/v1/lists/L1/tasks' &&
          req.url.queryParameters['pageToken'] == null) {
        return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'a',
                  'title': 'Septic Drains and Toilets',
                  'due': '2026-12-02T00:00:00.000Z'
                }
              ],
              'nextPageToken': 'next',
            }),
            200);
      }
      if (path == '/tasks/v1/lists/L1/tasks') {
        return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'b',
                  'title': 'Change Water Filter',
                  'due': '2027-01-01T00:00:00.000Z'
                }
              ]
            }),
            200);
      }
      if (path == '/tasks/v1/lists/L2/tasks') {
        return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'c',
                  'title': 'Spinach - Sow Outdoor',
                  'due': '2027-08-05T00:00:00.000Z'
                }
              ]
            }),
            200);
      }
      if (req.method == 'PATCH') {
        expect(jsonDecode(req.body), {'status': 'completed'});
        return http.Response('{}', 200);
      }
      return http.Response('nope', 404);
    });
    final bridge = GoogleTasksBridge(client: client);
    final tasks = await bridge.fetchAll('T');
    expect(tasks.map((t) => '${t.title} | ${t.listName} | ${t.due}'), [
      "Septic Drains and Toilets | roy.sidnell's list | 2026-12-02 00:00:00.000",
      "Change Water Filter | roy.sidnell's list | 2027-01-01 00:00:00.000",
      'Spinach - Sow Outdoor | Garden | 2027-08-05 00:00:00.000',
    ]);
    await bridge.complete('T', 'L1', 'a');
    expect(calls.last, 'PATCH /tasks/v1/lists/L1/tasks/a');

    final expired = GoogleTasksBridge(
        client: MockClient((_) async => http.Response('', 401)));
    await expectLater(
        expired.fetchAll('old'), throwsA(isA<GoogleAuthExpired>()));
  });

  test('maintenance and calendar links from the phone reach the TV', () async {
    SharedPreferences.setMockInitialValues({});
    final tvStore = await TvStore.load();
    final server = CalendarServer(tvStore);
    await server.start(port: 0, address: InternetAddress.loopbackIPv4);
    final phone = await PhoneStore.load();
    final c = await phone.startPairing('127.0.0.1', port: server.port);
    await phone.finishPairing(c, server.pairingCode.value!);

    phone.saveMaintenance(MaintenanceTask(
        id: 'm1',
        title: 'Furnace filter',
        due: DateTime(2026, 12, 3),
        every: 3,
        unit: IntervalUnit.months));
    phone.addSubscription('webcal://example.com/school.ics', 'School');
    await phone.sync();
    expect(tvStore.data.maintenance.single.title, 'Furnace filter');
    expect(tvStore.data.subscriptions.single.name, 'School');

    phone.maintenanceDone(phone.data.maintenance.single);
    await phone.sync();
    expect(tvStore.data.maintenance.single.lastDone, isNotNull);
    expect(tvStore.data.maintenance.single.due!.isAfter(DateTime(2026, 12, 3)),
        isTrue);

    // Events the TV downloaded come back to the phone, read-only.
    await tvStore.setSubscribed([
      CalendarEvent(
          id: 'sub:x:1',
          date: DateTime(2026, 12, 4),
          title: 'PD Day',
          source: 'School')
    ], {
      'x': 'ok'
    });
    await phone.sync();
    expect(phone.allEvents.single.source, 'School');
    await server.stop();
  });
}
