
import 'package:calendar_app_tv/calendar_screen.dart';
import 'package:calendar_app_tv/forecast_source.dart';
import 'package:calendar_app_tv/tv_store.dart';
import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoWeather extends ChangeNotifier implements ForecastSource {
  @override
  Forecast get forecast => const Forecast({}, null);
}

void main() {
  testWidgets('maintenance pop-up: add to notes, snooze, done (remote keys)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await TvStore.load();
    await store.apply([
      Ops.saveMaintenance(MaintenanceTask(
          id: 'f',
          title: 'Furnace filter',
          notes: '16x25x1',
          due: DateTime(2026, 12, 3),
          every: 3,
          unit: IntervalUnit.months)),
      Ops.googleTasks(parseGoogleTasks('L', 'My list', {
        'items': [
          {
            'id': 's',
            'title': 'Septic Drains and Toilets',
            'due': '2026-12-02T00:00:00.000Z'
          }
        ]
      })),
    ]);
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey<CalendarScreenState>();
    await tester.pumpWidget(MaterialApp(
      home: CalendarScreen(
        key: key,
        store: store,
        weather: _NoWeather(),
        pairingCode: ValueNotifier<String?>(null),
        clock: () => DateTime(2026, 12, 3, 9),
      ),
    ));
    await tester.pumpAndSettle();

    // Late one first.
    expect(find.text('Maintenance overdue'), findsOneWidget);
    expect(find.text('Septic Drains and Toilets'), findsWidgets);
    expect(find.text('1 of 2  ↑↓'), findsOneWidget);

    Future<void> k(LogicalKeyboardKey key, [int n = 1]) async {
      for (var i = 0; i < n; i++) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
    }

    await k(LogicalKeyboardKey.arrowDown); // the furnace filter
    expect(find.text('Maintenance due today'), findsOneWidget);
    await k(LogicalKeyboardKey.arrowRight, 2); // Add to notes
    await k(LogicalKeyboardKey.select);
    expect(store.data.notes.single.text, 'Furnace filter (16x25x1)');
    expect(find.text('Added ✓'), findsOneWidget);
    await k(LogicalKeyboardKey.arrowLeft, 2); // Done
    await k(LogicalKeyboardKey.select);
    expect(store.data.maintenance.firstWhere((t) => t.id == 'f').due,
        DateTime(2027, 3, 3));

    // Google task: Snooze hides it on the TV only, until tomorrow.
    await k(LogicalKeyboardKey.arrowRight); // Snooze
    await k(LogicalKeyboardKey.select);
    expect(store.data.snoozed['g:s'], DateTime(2026, 12, 4));
    expect(find.text('MAINTENANCE'),
        findsOneWidget); // the notes-panel section is still there
    expect(find.text('Maintenance overdue'), findsNothing); // pop-up gone
    expect(
        store.data.maintenance.firstWhere((t) => t.id == 'g:s').doneRequested,
        isFalse);
  });
}
