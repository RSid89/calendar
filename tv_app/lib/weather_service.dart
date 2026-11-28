import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';

import 'forecast_source.dart';
import 'tv_store.dart';

/// Looks up the town set from the phone and refreshes the forecast every
/// 30 minutes from Open-Meteo.
class WeatherService extends ChangeNotifier implements ForecastSource {
  WeatherService(this.store) {
    store.onPlaceChanged = refresh;
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => refresh());
    refresh();
  }

  final TvStore store;
  Timer? _timer;
  @override
  Forecast forecast = const Forecast({}, null);

  Future<void> refresh() async {
    final d = store.data;
    try {
      if (d.place.isEmpty) {
        forecast = const Forecast({}, null);
        notifyListeners();
        return;
      }
      if (d.latitude == null) {
        final (town, region) = splitPlace(d.place);
        final place = choosePlace(await _getJson(geocodeUrl(town)), region);
        await store.setResolvedPlace(place);
        if (place == null) return;
      }
      forecast =
          parseForecast(await _getJson(forecastUrl(d.latitude!, d.longitude!)));
      notifyListeners();
    } catch (e) {
      debugPrint(
          'weather refresh failed: $e'); // keep showing the last forecast
    }
  }

  Future<Map<String, Object?>> _getJson(Uri url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final res = await (await client.getUrl(url)).close();
      final text = await res.transform(utf8.decoder).join();
      return (jsonDecode(text) as Map).cast<String, Object?>();
    } finally {
      client.close(force: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
