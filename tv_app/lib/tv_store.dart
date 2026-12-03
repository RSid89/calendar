import 'dart:convert';
import 'dart:math';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Everything the TV remembers: the calendar, notes, place, paired phones.
class TvStore extends ChangeNotifier {
  TvStore._(this._prefs, this.data, this.phones);

  static Future<TvStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('calendar');
    final data = raw == null
        ? CalendarData()
        : CalendarData.fromJson((jsonDecode(raw) as Map).cast());
    final phones = (jsonDecode(prefs.getString('phones') ?? '{}') as Map)
        .cast<String, String>();
    return TvStore._(prefs, data, phones);
  }

  final SharedPreferences _prefs;
  final CalendarData data;

  /// Paired phones: token -> device name.
  final Map<String, String> phones;

  /// Called with true when the place for the weather changed.
  void Function()? onPlaceChanged;

  Future<void> apply(List<Map<String, Object?>> ops) async {
    var placeChanged = false;
    for (final op in ops) {
      placeChanged |= applyOp(data, op);
    }
    await _save();
    notifyListeners();
    if (placeChanged) onPlaceChanged?.call();
  }

  Future<void> setResolvedPlace(Place? p) async {
    data
      ..placeResolved = p?.label ?? ''
      ..latitude = p?.latitude
      ..longitude = p?.longitude;
    await _save();
    notifyListeners();
  }

  /// Events and status from subscribed calendars (filled in by the TV).
  Future<void> setSubscribed(
      List<CalendarEvent> events, Map<String, String> status) async {
    data.subscribed = events;
    data.subscriptionStatus
      ..clear()
      ..addAll(status);
    await _save();
    notifyListeners();
  }

  Future<String> addPhone(String device) async {
    final r = Random.secure();
    final token = List.generate(
        24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    phones[token] = device;
    await _prefs.setString('phones', jsonEncode(phones));
    return token;
  }

  Future<void> _save() =>
      _prefs.setString('calendar', jsonEncode(data.toJson()));
}
