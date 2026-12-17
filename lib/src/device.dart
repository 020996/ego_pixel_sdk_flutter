// Port of the RN SDK `device.ts`: the 16-field Meta `extinfo` and a user agent.
// Device values are injected via a [DeviceProbe] so `readDevice` is unit-testable
// without a real device.

import 'dart:io' as io;
import 'dart:ui' as ui;

import 'types.dart';

/// OS / version / screen / locale / timezone values `readDevice` needs. In
/// tests, build one by hand; in production, use [DeviceProbe.current].
class DeviceProbe {
  const DeviceProbe({
    required this.isAndroid,
    required this.osVersion,
    required this.androidModel,
    required this.physicalWidth,
    required this.physicalHeight,
    required this.pixelRatio,
    required this.locale,
    required this.tzAbbr,
    required this.timeZone,
  });

  /// Best-effort probe from `dart:io` / `dart:ui`.
  ///
  /// ponytail: tzAbbr/timeZone are the device's abbreviated zone, not an IANA
  /// name — the app normally passes the shop's IANA zone in config, so the
  /// device zone is only a fallback. Inject a probe with a real IANA zone (e.g.
  /// via flutter_timezone) if the fallback must be exact.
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
      osVersion: io.Platform.operatingSystemVersion,
      androidModel: '',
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

  /// Device model, Android only ('' on iOS unless [deviceModel] overrides).
  final String androidModel;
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
  final model = deviceModel ?? (android ? probe.androidModel : '');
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
