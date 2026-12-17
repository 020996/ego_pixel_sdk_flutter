import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('ids and shop-local time from the doc example', () {
    expect(numericId('gid://shopify/Product/8123456789'), '8123456789');
    expect(numericId(44012345678901), '44012345678901');
    expect(localWallClockMs(1797407737000, 'America/New_York'), 1797389737000);
  });
}
