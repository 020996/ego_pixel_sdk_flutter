import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('readDevice builds the 16-field extinfo and user agent', () {
    const probe = DeviceProbe(
      isAndroid: false,
      osVersion: '17.4',
      model: 'iPhone16,2',
      physicalWidth: 1179,
      physicalHeight: 2556,
      pixelRatio: 3,
      locale: 'en-US',
      tzAbbr: 'EST',
      timeZone: 'America/New_York',
    );
    const app = AppInfo(
      packageName: 'com.shop.app',
      version: '2.3.0',
      build: '45',
      name: 'ShopApp',
    );

    final d = readDevice(app, probe: probe);

    expect(d.os, 'ios');
    expect(d.extinfo, [
      'i2', 'com.shop.app', '2.3.0', '2.3.0 (45)', '17.4', 'iPhone16,2',
      'en_US', 'EST', '', '1179', '2556', '3', '', '', '', 'America/New_York',
    ]);
    expect(d.userAgent, 'ShopApp/2.3.0 (iOS 17.4; iPhone16,2)');
  });
}
