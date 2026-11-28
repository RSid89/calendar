import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';

/// Where the calendar gets its weather from (real service, or a preview).
abstract class ForecastSource implements Listenable {
  Forecast get forecast;
}
