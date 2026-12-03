import 'dart:io';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/services.dart';
import 'package:nsd/nsd.dart' as nsd;

import 'found_tv.dart';

const isWebVersion = false;
const deviceName = 'Android phone';

/// The TV this page was loaded from (web version only).
({String host, int port})? get servedByTv => null;

const _permissions = MethodChannel('calendar_app/permissions');

/// Asks Android for the "Nearby devices" permission needed to reach the TV.
Future<bool> requestLocalNetwork() async {
  if (!Platform.isAndroid) return true;
  try {
    return await _permissions.invokeMethod<bool>('requestLocalNetwork') ??
        false;
  } on MissingPluginException {
    return true;
  }
}

/// Looks for Calendar App TVs on the Wi-Fi for a few seconds.
Future<List<FoundTv>> discoverTvs(
    {Duration wait = const Duration(seconds: 4)}) async {
  await requestLocalNetwork();
  final discovery = await nsd.startDiscovery(calendarServiceType,
      ipLookupType: nsd.IpLookupType.v4);
  await Future<void>.delayed(wait);
  final found = <FoundTv>[];
  for (final s in discovery.services) {
    final ip = s.addresses
        ?.where((a) => a.type == InternetAddressType.IPv4)
        .firstOrNull;
    final host = ip?.address ?? s.host;
    // The same TV can be announced twice (e.g. "Calendar App TV (2)" after a
    // reinstall); show each address once.
    if (host != null && !found.any((f) => f.host == host)) {
      found.add(FoundTv(s.name ?? 'Calendar App TV', host));
    }
  }
  await nsd.stopDiscovery(discovery);
  return found;
}
