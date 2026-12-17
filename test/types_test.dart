import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TrackingConfig.fromJson parses pixels and platform', () {
    final cfg = TrackingConfig.fromJson({
      'shop': 'lab-store-9248.myshopify.com',
      'currency': 'USD',
      'timezone': 'America/New_York',
      'appEnabled': true,
      'pixels': [
        {
          'name': 'App - Meta',
          'pixelId': '1234567890123456',
          'platform': 'FACEBOOK',
          'enableConversionsAPI': true,
          'testEventCode': 'TEST12345',
          'eventSettings': ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
          'customerInfoParameters': ['email', 'phone', 'external_id'],
          'trackingAllPages': true,
          'productGroupIds': <String>[],
          'specificTags': <String>[],
        },
        {
          'name': 'App - TikTok',
          'pixelId': 'DBG65HJC77U3VQV6J1I0',
          'platform': 'TIKTOK',
          'enableConversionsAPI': true,
          'testEventCode': null,
          'eventSettings': ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
          'customerInfoParameters': <String>[],
          'trackingAllPages': false,
          'productGroupIds': ['gid://shopify/Product/8123456789'],
          'specificTags': <String>[],
        },
      ],
    });

    expect(cfg.pixels[1].platform, Platform.tiktok);
    expect(cfg.pixels[0].eventSettings.length, 3);
    expect(cfg.timezone, 'America/New_York');
  });
}
