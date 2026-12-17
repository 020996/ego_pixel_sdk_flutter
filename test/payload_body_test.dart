import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

String h(String s) => crypto.sha256.convert(utf8.encode(s)).toString();

final fb = PixelConfig(
  name: 'App - Meta',
  pixelId: '1234567890123456',
  platform: Platform.facebook,
  enableConversionsAPI: true,
  testEventCode: 'TEST12345',
  eventSettings: const ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
  customerInfoParameters: const ['email', 'phone', 'external_id'],
  trackingAllPages: true,
  productGroupIds: const [],
  specificTags: const [],
);

final tt = PixelConfig(
  name: 'App - TikTok',
  pixelId: 'DBG65HJC77U3VQV6J1I0',
  platform: Platform.tiktok,
  enableConversionsAPI: true,
  testEventCode: null,
  eventSettings: const ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
  customerInfoParameters: const [],
  trackingAllPages: false,
  productGroupIds: const ['gid://shopify/Product/8123456789'],
  specificTags: const [],
);

final items = [
  const LineItem(
    variantId: 'gid://shopify/ProductVariant/44012345678901',
    productId: 8123456789,
    quantity: 2,
    price: 175,
    name: 'Snowboard',
  ),
];

Context context({String? timezone = 'America/New_York'}) => Context(
      config: TrackingConfig(
        shop: 'lab-store-9248.myshopify.com',
        currency: 'USD',
        timezone: timezone,
        appEnabled: true,
        pixels: [fb, tt],
      ),
      device: const DeviceInfo(
        os: 'ios',
        extinfo: [
          'i2', 'com.shop.app', '2.3.0', '2.3.0 (45)', '17.4', '', 'en_US',
          'EST', '', '1179', '2556', '3', '', '', '', 'America/New_York',
        ],
        userAgent: 'ShopApp/2.3.0 (iOS 17.4)',
      ),
      customer: const Customer(
        email: ' A@B.com ',
        phone: '+84 912 345 678',
        firstName: 'An',
        country: 'us',
        customerId: 'gid://shopify/Customer/99',
      ),
      anonId: 'anon-1',
      advertiserTracking: false,
      advertisingId: 'IDFA',
      now: 1797407737000,
      actionId: 'aid_1',
    );

final purchase = EventInput(
  eventName: 'Purchase',
  idBase: '5678901234',
  orderId: '5678901234',
  value: 350,
  items: items,
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('facebook body', () {
    final b = buildBody(fb, purchase, context());
    final e = (b['data'] as List)[0] as Map<String, dynamic>;

    expect(b['platform'], isNull);
    expect(b['testEventCode'], 'TEST12345');
    expect(b['timestampLocal'], 1797389737000);
    expect(e['event_id'], '5678901234_Purchase');
    expect(e['event_time'], 1797407737);
    expect(e['action_source'], 'app');
    expect((e['app_data'] as Map)['advertiser_tracking_enabled'], false);
    expect(e['user_data'], {
      'client_user_agent': 'ShopApp/2.3.0 (iOS 17.4)',
      'anon_id': 'anon-1',
      'em': h('a@b.com'),
      'ph': h('84912345678'),
      'external_id': [h('99')],
    });
    expect(e['custom_data'], {
      'content_type': 'product',
      'content_ids': ['44012345678901'],
      'contents': [
        {
          'id': '44012345678901',
          'product_id': '8123456789',
          'quantity': 2,
          'item_price': 350,
        }
      ],
      'num_items': 2,
      'value': 350,
      'currency': 'USD',
      'order_id': '5678901234',
    });
    expect(e['country_raw'], 'US');
  });

  test('tiktok body: no PII allowed, no app_data, name kept', () {
    final b = buildBody(
      tt,
      EventInput(
        eventName: 'InitiateCheckout',
        idBase: 'ck_1',
        value: 350,
        items: items,
      ),
      context(),
    );
    final e = (b['data'] as List)[0] as Map<String, dynamic>;

    expect(b['platform'], 'tiktok');
    expect(b.containsKey('testEventCode'), false);
    expect(b['ttclid'], isNull);
    expect(e['app_data'], isNull);
    expect(e['event_id'], 'ck_1_InitiateCheckout');
    expect(e['user_data'], {'user_agent': 'ShopApp/2.3.0 (iOS 17.4)'});
    expect((e['custom_data'] as Map)['order_id'], isNull);
    expect(((e['custom_data'] as Map)['contents'] as List)[0]['name'], 'Snowboard');
    expect(e['event_source_url'], 'https://lab-store-9248.myshopify.com');
  });

  test('non-checkout events custom_data', () {
    final pv = (buildBody(
      fb,
      EventInput(eventName: 'PageView', idBase: 'eid_1', contentName: 'Home'),
      context(),
    )['data'] as List)[0] as Map<String, dynamic>;
    expect(pv['custom_data'], {'content_name': 'Home'});
    expect(pv['event_id'], 'eid_1_PageView');

    final s = (buildBody(
      fb,
      EventInput(eventName: 'Search', idBase: 'eid_2', searchString: 'boots'),
      context(),
    )['data'] as List)[0] as Map<String, dynamic>;
    expect(s['custom_data'], {'search_string': 'boots'});

    final vc = (buildBody(
      fb,
      EventInput(
        eventName: 'ViewContent',
        idBase: 'eid_3',
        value: 350,
        items: items,
        contentName: 'Snowboard',
      ),
      context(),
    )['data'] as List)[0] as Map<String, dynamic>;
    final vcd = vc['custom_data'] as Map;
    expect(vcd['content_type'], 'product');
    expect(vcd['content_ids'], ['44012345678901']);
    expect(vcd['value'], 350);
    expect(vcd['content_name'], 'Snowboard');
    expect(vcd['order_id'], isNull);

    final col = (buildBody(
      fb,
      EventInput(
        eventName: 'ViewCollection',
        idBase: 'eid_4',
        collectionId: 'gid://shopify/Collection/555',
        collectionName: 'Winter',
      ),
      context(),
    )['data'] as List)[0] as Map<String, dynamic>;
    final cold = col['custom_data'] as Map;
    expect(cold['content_type'], 'product_group');
    expect(cold['content_ids'], ['555']);
    expect(cold['content_category'], 'Winter');
    expect(cold['contents'], isNull);
  });

  test('config.timezone null falls back to device zone without throwing', () {
    expect(() => buildBody(fb, purchase, context(timezone: null)), returnsNormally);
  });
}
