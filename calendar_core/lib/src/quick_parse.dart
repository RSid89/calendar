/// Picks a time out of typed or spoken text, e.g. "Dentist at 3 p.m." or
/// "Soccer 5:50-6:35pm", so the remote and voice don't need time pickers.
library;

import 'models.dart';

class QuickEntry {
  const QuickEntry(this.title, this.start, this.end);
  final String title;
  final TimeOfDayMinutes? start, end;
}

final _ampm = r'(a\.?\s?m\.?|p\.?\s?m\.?)';
final _range = RegExp(
    '(?:\\bfrom\\s+)?\\b(\\d{1,2})(?::(\\d{2}))?\\s*$_ampm?\\s*(?:-|–|to|until)\\s*(\\d{1,2})(?::(\\d{2}))?\\s*$_ampm',
    caseSensitive: false);
final _single = RegExp(
    '(?:\\b(?:at|@)\\s*|@\\s*)?\\b(\\d{1,2})(?::(\\d{2}))?\\s*$_ampm',
    caseSensitive: false);
final _noon = RegExp(r'(?:\bat\s+)?\bnoon\b', caseSensitive: false);

int? _to24(String h, String? m, String? ampm) {
  var hour = int.parse(h);
  final min = m == null ? 0 : int.parse(m);
  if (hour > 23 || min > 59) return null;
  if (ampm != null) {
    if (hour < 1 || hour > 12) return null;
    final pm = ampm.toLowerCase().startsWith('p');
    hour = hour % 12 + (pm ? 12 : 0);
  }
  return hour * 60 + min;
}

String _clean(String s) => s
    .replaceAll(RegExp(r'\s{2,}'), ' ')
    .replaceAll(RegExp(r'^[\s,.\-–]+|[\s,.\-–]+$'), '')
    .trim();

QuickEntry parseQuickEntry(String text) {
  final r = _range.firstMatch(text);
  if (r != null) {
    final endMin = _to24(r[4]!, r[5], r[6]);
    var startMin = _to24(r[1]!, r[2], r[3] ?? r[6]);
    if (startMin != null &&
        endMin != null &&
        r[3] == null &&
        startMin > endMin) {
      startMin =
          _to24(r[1]!, r[2], r[6]!.toLowerCase().startsWith('p') ? 'am' : 'pm');
    }
    if (startMin != null && endMin != null) {
      return QuickEntry(_clean(text.replaceRange(r.start, r.end, ' ')),
          TimeOfDayMinutes(startMin), TimeOfDayMinutes(endMin));
    }
  }
  final s = _single.firstMatch(text);
  if (s != null) {
    final m = _to24(s[1]!, s[2], s[3]);
    if (m != null) {
      return QuickEntry(_clean(text.replaceRange(s.start, s.end, ' ')),
          TimeOfDayMinutes(m), null);
    }
  }
  final n = _noon.firstMatch(text);
  if (n != null) {
    return QuickEntry(_clean(text.replaceRange(n.start, n.end, ' ')),
        const TimeOfDayMinutes.hm(12, 0), null);
  }
  return QuickEntry(_clean(text), null, null);
}

/// Capitalises the first letter (speech results often come back lower-case).
String sentenceCase(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
