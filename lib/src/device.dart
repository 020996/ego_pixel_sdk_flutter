// Port of the RN SDK `device.ts`: the 16-field Meta `extinfo` and a user agent.
// Device values are injected via a [DeviceProbe] so `readDevice` is unit-testable
// without a real device.

import 'dart:io' as io;
import 'dart:ui' as ui;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'types.dart';

/// OS / version / screen / locale / timezone values `readDevice` needs. In
/// tests, build one by hand; in production, use [DeviceProbe.create].
class DeviceProbe {
  const DeviceProbe({
    required this.isAndroid,
    required this.osVersion,
    required this.model,
    required this.physicalWidth,
    required this.physicalHeight,
    required this.pixelRatio,
    required this.locale,
    required this.tzAbbr,
    required this.timeZone,
  });

  /// Plugin-backed probe: real model, clean OS version, IANA timezone (the
  /// values Meta `extinfo` wants). Each falls back to [current] if its plugin throws.
  static Future<DeviceProbe> create() async {
    final base = DeviceProbe.current();
    var osVersion = base.osVersion;
    var model = '';
    try {
      final info = DeviceInfoPlugin();
      if (base.isAndroid) {
        final a = await info.androidInfo;
        osVersion = a.version.release;
        model = a.model;
      } else {
        final i = await info.iosInfo;
        osVersion = i.systemVersion;
        model = i.utsname.machine;
      }
    } catch (_) {
      osVersion = base.osVersion;
    }
    var iana = base.timeZone;
    try {
      iana = await FlutterTimezone.getLocalTimezone();
    } catch (_) {
      iana = base.timeZone;
    }
    return DeviceProbe(
      isAndroid: base.isAndroid,
      osVersion: osVersion,
      model: model,
      physicalWidth: base.physicalWidth,
      physicalHeight: base.physicalHeight,
      pixelRatio: base.pixelRatio,
      locale: base.locale,
      tzAbbr: base.tzAbbr,
      timeZone: iana,
    );
  }

  /// Sync `dart:io`/`dart:ui` best-effort probe: fallback for [create] and the
  /// base tests build. Model '' and timezone is the device zone, not IANA.
  factory DeviceProbe.current() {
    final dispatcher = ui.PlatformDispatcher.instance;
    final view = dispatcher.implicitView;
    final size = view?.physicalSize ?? ui.Size.zero;
    final ratio = view?.devicePixelRatio ?? 1.0;
    final locale = dispatcher.locale;
    final localeStr = locale.countryCode != null
        ? '${locale.languageCode}-${locale.countryCode}'
        : locale.languageCode;
    final zoneName = DateTime.now().timeZoneName;
    return DeviceProbe(
      isAndroid: io.Platform.isAndroid,
      osVersion: _osVersionNumber(io.Platform.operatingSystemVersion),
      model: '',
      physicalWidth: size.width.round(),
      physicalHeight: size.height.round(),
      pixelRatio: ratio,
      locale: localeStr,
      tzAbbr: zoneName,
      timeZone: zoneName,
    );
  }

  final bool isAndroid;
  final String osVersion;

  /// Device model, e.g. `Pixel 8` / `iPhone16,2`. '' when unavailable.
  final String model;
  final int physicalWidth;
  final int physicalHeight;
  final num pixelRatio;

  /// BCP-47 locale, e.g. en-US.
  final String locale;

  /// Short zone name, e.g. EST.
  final String tzAbbr;

  /// IANA zone name, e.g. America/New_York.
  final String timeZone;
}

/// Meta app_data.extinfo (16 strings) and a user agent.
DeviceInfo readDevice(
  AppInfo app, {
  String? deviceModel,
  required DeviceProbe probe,
}) {
  final android = probe.isAndroid;
  final model = deviceModel ?? probe.model;
  return DeviceInfo(
    os: android ? 'android' : 'ios',
    extinfo: [
      android ? 'a2' : 'i2',
      app.packageName,
      app.version,
      '${app.version} (${app.build})',
      probe.osVersion,
      model,
      probe.locale.replaceFirst('-', '_'),
      probe.tzAbbr,
      '',
      '${probe.physicalWidth}',
      '${probe.physicalHeight}',
      _ratioStr(probe.pixelRatio),
      '',
      '',
      '',
      probe.timeZone,
    ],
    userAgent:
        '${app.name ?? app.packageName}/${app.version} (${android ? 'Android' : 'iOS'} ${probe.osVersion}${model.isNotEmpty ? '; $model' : ''})',
  );
}

String _ratioStr(num r) =>
    r == r.roundToDouble() ? r.toInt().toString() : r.toString();

/// Extracts the numeric version from a verbose OS string, e.g. iOS's
/// "Version 26.5 (Build 23F77)" -> "26.5". Returns the input if no number.
String _osVersionNumber(String raw) {
  final m = RegExp(r'\d+(\.\d+)*').firstMatch(raw);
  return m?.group(0) ?? raw;
}
