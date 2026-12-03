import 'dart:io';

import 'package:calendar_app_tv/subscription_service.dart';
import 'package:calendar_app_tv/tv_store.dart';
import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Kept apart from widget tests: those replace HttpClient with a fake.
void main() {
  test('subscribed calendars are downloaded and kept if a later download fails',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = await TvStore.load();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var fail = false;
    server.listen((req) {
      if (fail) {
        req.response.statusCode = 500;
      } else {
        req.response.headers.contentType = ContentType('text', 'calendar');
        req.response.write(
            'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:a\r\nDTSTART;VALUE=DATE:'
            '${DateTime.now().year}1204\r\nSUMMARY:PD Day\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n');
      }
      req.response.close();
    });
    final service = SubscriptionService(store);
    await store.apply([
      Ops.addSubscription(Subscription(
          id: 's1',
          url: 'http://127.0.0.1:${server.port}/school.ics',
          name: 'School'))
    ]);
    for (var i = 0; i < 50 && store.data.subscribed.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(store.data.subscribed.single.title, 'PD Day');
    expect(store.data.subscribed.single.source, 'School');
    expect(store.data.subscriptionStatus['s1'], startsWith('1 events'));

    fail = true;
    await service.refresh();
    expect(store.data.subscribed.single.title, 'PD Day'); // last good copy
    expect(
        store.data.subscriptionStatus['s1'], startsWith("Couldn't download"));

    await store.apply([Ops.removeSubscription('s1')]);
    expect(store.data.subscribed, isEmpty);
    service.dispose();
    await server.close(force: true);
  });
}
