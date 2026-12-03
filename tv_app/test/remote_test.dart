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

/// Drives the TV screen with remote keys, like the Streamer's remote.
void main() {
  late TvStore store;
  final key = GlobalKey<CalendarScreenState>();
  String? spoken;

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    store = await TvStore.load();
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: CalendarScreen(
        key: key,
        store: store,
        weather: _NoWeather(),
        pairingCode: ValueNotifier<String?>(null),
        clock: () => DateTime(2026, 11, 26, 10), // a Thursday
        listen: ({String prompt = ''}) async => spoken,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey k,
      [int times = 1]) async {
    for (var i = 0; i < times; i++) {
      await tester.sendKeyEvent(k);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('arrows move between days, across months and into the notes',
      (tester) async {
    await open(tester);
    final s = key.currentState!;
    await press(tester,
        LogicalKeyboardKey.arrowRight); // first press shows the highlight
    expect(s.selectedDay, DateTime(2026, 11, 26));
    await press(tester, LogicalKeyboardKey.arrowDown); // Dec 3
    expect(s.selectedDay, DateTime(2026, 12, 3));
    await press(tester, LogicalKeyboardKey.arrowUp, 2); // Nov 19
    expect(s.selectedDay, DateTime(2026, 11, 19));
    await press(tester, LogicalKeyboardKey.arrowRight, 2); // Sat Nov 21
    expect(s.selectedDay, DateTime(2026, 11, 21));
    await press(tester, LogicalKeyboardKey.arrowRight); // into the notes
    expect(s.noteFocus, 0);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(s.noteFocus, isNull);
    await press(tester, LogicalKeyboardKey.mediaFastForward);
    expect(s.selectedDay, DateTime(2026, 12, 21));
    s.handleBack(); // back to today
    await tester.pumpAndSettle();
    expect(s.selectedDay, DateTime(2026, 11, 26));
  });

  testWidgets(
      'add an entry with the keyboard; the time is picked out of the text',
      (tester) async {
    await open(tester);
    await press(tester, LogicalKeyboardKey.arrowRight); // highlight today
    await press(tester, LogicalKeyboardKey.select); // open the day
    expect(key.currentState!.panelOpen, isTrue);
    expect(find.text('Add entry'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select); // Add entry -> form
    expect(find.text('New entry'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select); // start typing
    await tester.enterText(find.byType(TextField), 'Dentist at 3pm');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('3pm'), findsOneWidget); // Starts row filled in
    await press(
        tester, LogicalKeyboardKey.arrowDown, 4); // speak, date, to, starts
    await press(tester, LogicalKeyboardKey.arrowDown); // ends
    await press(
        tester, LogicalKeyboardKey.arrowRight, 4); // 3pm + 1h, then +15 x3
    await press(tester, LogicalKeyboardKey.arrowDown, 2); // repeat, save
    await press(tester, LogicalKeyboardKey.select);
    final e = store.data.events.single;
    expect((e.title, e.date, e.start?.format(), e.end?.format()),
        ('Dentist', DateTime(2026, 11, 26), '3pm', '4:45pm'));
    expect(find.text('Dentist'),
        findsWidgets); // back in the list, and on the calendar
    key.currentState!.handleBack(); // close the panel
    await tester.pumpAndSettle();
    expect(key.currentState!.panelOpen, isFalse);
  });

  testWidgets('voice: a spoken multi-day entry', (tester) async {
    await open(tester);
    spoken = 'family trip';
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.select); // day panel
    await press(tester, LogicalKeyboardKey.select); // new entry
    await press(tester, LogicalKeyboardKey.arrowDown); // Speak
    await press(tester, LogicalKeyboardKey.select);
    await press(tester, LogicalKeyboardKey.arrowDown, 2); // date, to
    await press(tester, LogicalKeyboardKey.arrowRight, 3); // to = Nov 29
    // multi-day hides the repeat rows: starts, ends, save
    await press(tester, LogicalKeyboardKey.arrowDown, 3);
    await press(tester, LogicalKeyboardKey.select);
    final e = store.data.events.single;
    expect((e.title, e.date, e.endDate),
        ('Family trip', DateTime(2026, 11, 26), DateTime(2026, 11, 29)));
  });

  testWidgets('notes: add by voice, cross off with OK, delete by holding OK',
      (tester) async {
    await open(tester);
    spoken = 'milk and eggs';
    await press(tester, LogicalKeyboardKey.arrowRight); // highlight Thu
    await press(tester, LogicalKeyboardKey.arrowRight, 2); // Sat
    await press(tester, LogicalKeyboardKey.arrowRight); // notes: Add note
    await press(tester, LogicalKeyboardKey.select); // add-note panel
    await press(tester, LogicalKeyboardKey.arrowDown); // Speak
    await press(tester, LogicalKeyboardKey.select); // fills text, moves to Save
    await press(tester, LogicalKeyboardKey.select); // Save
    expect(store.data.notes.single.text, 'Milk and eggs');
    expect(key.currentState!.panelOpen, isFalse);

    await press(tester, LogicalKeyboardKey.arrowDown); // the note
    await press(tester, LogicalKeyboardKey.select);
    expect(store.data.notes.single.done, isTrue);

    // Hold OK: key down, repeats, key up.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('Delete note?'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select); // Delete
    expect(store.data.notes, isEmpty);
  });
}
