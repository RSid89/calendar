/// Open-Meteo (free, no key): finding a town and reading its forecast.
library;

import 'models.dart';

const _provinces = {
  'AB': 'Alberta',
  'BC': 'British Columbia',
  'MB': 'Manitoba',
  'NB': 'New Brunswick',
  'NL': 'Newfoundland and Labrador',
  'NS': 'Nova Scotia',
  'NT': 'Northwest Territories',
  'NU': 'Nunavut',
  'ON': 'Ontario',
  'PE': 'Prince Edward Island',
  'QC': 'Quebec',
  'SK': 'Saskatchewan',
  'YT': 'Yukon',
};

/// Splits "Guelph, ON" into ("Guelph", "Ontario").
(String, String?) splitPlace(String place) {
  final parts =
      place.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return ('', null);
  if (parts.length == 1) return (parts.first, null);
  final region = parts[1];
  return (parts.first, _provinces[region.toUpperCase()] ?? region);
}

Uri geocodeUrl(String town) => Uri.https(
    'geocoding-api.open-meteo.com',
    '/v1/search',
    {'name': town, 'count': '10', 'language': 'en', 'format': 'json'});

class Place {
  const Place(this.label, this.latitude, this.longitude);
  final String label;
  final double latitude, longitude;
}

/// Picks the best geocoding result, preferring one in the requested region.
Place? choosePlace(Map<String, Object?> json, String? region) {
  final results = (json['results'] as List?)?.cast<Map>() ?? const [];
  if (results.isEmpty) return null;
  Map pick = results.first;
  if (region != null) {
    final r = region.toLowerCase();
    for (final x in results) {
      final admin = (x['admin1'] as String? ?? '').toLowerCase();
      final country = (x['country'] as String? ?? '').toLowerCase();
      final code = (x['country_code'] as String? ?? '').toLowerCase();
      if (admin == r || country == r || code == r) {
        pick = x;
        break;
      }
    }
  }
  final label = [pick['name'], pick['admin1'], pick['country']]
      .whereType<String>()
      .where((s) => s.isNotEmpty)
      .join(', ');
  return Place(label, (pick['latitude'] as num).toDouble(),
      (pick['longitude'] as num).toDouble());
}

Uri forecastUrl(double lat, double lon) =>
    Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$lat',
      'longitude': '$lon',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
      'current': 'temperature_2m,weather_code',
      'timezone': 'auto',
      'past_days': '31',
      'forecast_days': '16',
    });

class Forecast {
  const Forecast(this.days, this.current);
  final Map<DateTime, DayWeather> days;
  final CurrentWeather? current;
}

Forecast parseForecast(Map<String, Object?> json) {
  final daily = (json['daily'] as Map?)?.cast<String, Object?>() ?? const {};
  final times = (daily['time'] as List?) ?? const [];
  final hi = (daily['temperature_2m_max'] as List?) ?? const [];
  final lo = (daily['temperature_2m_min'] as List?) ?? const [];
  final codes = (daily['weather_code'] as List?) ?? const [];
  final days = <DateTime, DayWeather>{};
  for (var i = 0; i < times.length; i++) {
    if (i >= hi.length || i >= lo.length || hi[i] == null || lo[i] == null)
      continue;
    final p = (times[i] as String).split('-').map(int.parse).toList();
    days[DateTime(p[0], p[1], p[2])] = DayWeather(
      high: (hi[i] as num).round(),
      low: (lo[i] as num).round(),
      sky: skyFromWmo(i < codes.length ? (codes[i] as num? ?? 3).toInt() : 3),
    );
  }
  final cur = (json['current'] as Map?)?.cast<String, Object?>();
  final current = cur == null || cur['temperature_2m'] == null
      ? null
      : CurrentWeather(
          temp: (cur['temperature_2m'] as num).round(),
          sky: skyFromWmo((cur['weather_code'] as num? ?? 3).toInt()));
  return Forecast(days, current);
}
