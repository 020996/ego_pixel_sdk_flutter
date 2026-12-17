import 'dart:convert';

import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

const goodToken = 'ext_isRs7g83SYzWJN8I5EsTGRd_nwfgiCPc';

Map<String, dynamic> pixelMap({
  required String name,
  required String pixelId,
  required String platform,
  String? testEventCode,
  required List<String> eventSettings,
  List<String> customerInfoParameters = const [],
  bool trackingAllPages = true,
  List<String> productGroupIds = const [],
  List<String> specificTags = const [],
}) =>
    {
      'name': name,
      'pixelId': pixelId,
      'platform': platform,
      'enableConversionsAPI': true,
      'testEventCode': testEventCode,
      'eventSettings': eventSettings,
      'customerInfoParameters': customerInfoParameters,
      'trackingAllPages': trackingAllPages,
      'productGroupIds': productGroupIds,
      'specificTags': specificTags,
    };

String configJson(List<Map<String, dynamic>> pixels) => jsonEncode({
      'data': {
        'shop': 'lab-store-9248.myshopify.com',
        'currency': 'USD',
        'timezone': 'America/New_York',
        'appEnabled': true,
        'pixels': pixels,
      },
    });

class FakeSender {
  FakeSender({required this.configBody, this.eventStatus = 200});

  final String configBody;
  int eventStatus;
  final posts = <Map<String, dynamic>>[];
  int calls = 0;

  Future<HttpReply> call(
    String url, {
    required String method,
    required Map<String, String> headers,
    String? body,
  }) async {
    calls++;
    if (method == 'GET') return HttpReply(status: 200, body: configBody);
    posts.add(jsonDecode(body!) as Map<String, dynamic>);
    return HttpReply(status: eventStatus, body: '{}');
  }
}

class MemStorage implements KeyValueStorage {
  final _m = <String, String>{};
  @override
  Future<String?> getItem(String key) async => _m[key];
  @override
  Future<void> setItem(String key, String value) async => _m[key] = value;
}

List<LineItem> get _items => const [
      LineItem(
        variantId: 'gid://shopify/ProductVariant/44012345678901',
        productId: 8123456789,
        quantity: 2,
        price: 175,
        name: 'Snowboard',
      ),
    ];

final _twoPixels = [
  pixelMap(
    name: 'App - Meta',
    pixelId: '1234567890123456',
    platform: 'FACEBOOK',
    testEventCode: 'TEST12345',
    eventSettings: const ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
    customerInfoParameters: const ['email', 'phone', 'external_id'],
  ),
  pixelMap(
    name: 'App - TikTok',
    pixelId: 'DBG65HJC77U3VQV6J1I0',
    platform: 'TIKTOK',
    eventSettings: const ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
    trackingAllPages: false,
    productGroupIds: const ['gid://shopify/Product/8123456789'],
  ),
];

PurchaseInput get _purchase =>
    PurchaseInput(orderId: '5678901234', value: 350, items: _items);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tzdata.initializeTimeZones);

  const app = AppInfo(packageName: 'com.shop.app', version: '2.3.0', build: '45');

  test('bad token: nothing is sent', () async {
    final sender = FakeSender(configBody: configJson(_twoPixels));
    final t = ExternalTracking();
    await t.init(InitOptions(
      token: 'ext_short',
      app: app,
      storage: MemStorage(),
      httpSender: sender.call,
    ));

    final res = await t.pageView();
    expect(res, isEmpty);
    expect(sender.calls, 0);
  });

  test('good token: purchase sends to both pixels, FB event_id correct', () async {
    final sender = FakeSender(configBody: configJson(_twoPixels));
    final t = ExternalTracking();
    await t.init(InitOptions(
      token: goodToken,
      app: app,
      storage: MemStorage(),
      httpSender: sender.call,
    ));

    final res = await t.purchase(_purchase);
    expect(res.length, 2);
    expect(res.every((r) => r.status == 200), isTrue);

    final fbPost = sender.posts.firstWhere((p) => p['pixelId'] == '1234567890123456');
    final e = (fbPost['data'] as List)[0] as Map<String, dynamic>;
    expect(e['event_id'], '5678901234_Purchase');
  });

  test('events 403 stops further sending', () async {
    final sender = FakeSender(configBody: configJson(_twoPixels), eventStatus: 403);
    final t = ExternalTracking();
    await t.init(InitOptions(
      token: goodToken,
      app: app,
      storage: MemStorage(),
      httpSender: sender.call,
    ));

    final first = await t.purchase(_purchase);
    expect(first.every((r) => r.status == 403), isTrue);

    final second = await t.purchase(_purchase);
    expect(second, isEmpty);
  });

  test('viewCart: only the FB pixel receives it when TikTok lacks ViewCart', () async {
    final pixels = [
      pixelMap(
        name: 'App - Meta',
        pixelId: '1234567890123456',
        platform: 'FACEBOOK',
        eventSettings: const ['ViewCart'],
      ),
      pixelMap(
        name: 'App - TikTok',
        pixelId: 'DBG65HJC77U3VQV6J1I0',
        platform: 'TIKTOK',
        eventSettings: const ['Purchase'],
      ),
    ];
    final sender = FakeSender(configBody: configJson(pixels));
    final t = ExternalTracking();
    await t.init(InitOptions(
      token: goodToken,
      app: app,
      storage: MemStorage(),
      httpSender: sender.call,
    ));

    final res = await t.viewCart(CartInput(value: 350, items: _items));
    expect(res.length, 1);
    expect(res.first.platform, Platform.facebook);
  });
}
