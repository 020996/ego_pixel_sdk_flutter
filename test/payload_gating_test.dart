import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

PixelConfig pixel({
  String platform = 'FACEBOOK',
  List<String> eventSettings = const [],
  bool trackingAllPages = true,
  List<String> productGroupIds = const [],
  List<String> specificTags = const [],
}) =>
    PixelConfig(
      name: 'p',
      pixelId: 'x',
      platform: platform == 'TIKTOK' ? Platform.tiktok : Platform.facebook,
      enableConversionsAPI: true,
      testEventCode: null,
      eventSettings: eventSettings,
      customerInfoParameters: const [],
      trackingAllPages: trackingAllPages,
      productGroupIds: productGroupIds,
      specificTags: specificTags,
    );

LineItem item({Object productId = 8123456789, List<String>? tags}) => LineItem(
      variantId: 'gid://shopify/ProductVariant/44012345678901',
      productId: productId,
      quantity: 2,
      price: 175,
      name: 'Snowboard',
      tags: tags,
    );

void main() {
  final tt = pixel(
    platform: 'TIKTOK',
    eventSettings: ['InitiateCheckout', 'AddPaymentInfo', 'Purchase'],
    trackingAllPages: false,
    productGroupIds: ['gid://shopify/Product/8123456789'],
  );

  test('pixel filter: eventSettings and productGroupIds', () {
    final items = [item()];

    expect(shouldSend(tt, 'Purchase', items), isTrue);
    expect(shouldSend(tt, 'Purchase', [item(productId: 1)]), isFalse);

    final fbOnlyPurchase = pixel(eventSettings: ['Purchase']);
    expect(shouldSend(fbOnlyPurchase, 'AddPaymentInfo', items), isFalse);

    final ttNoGroups = pixel(
      platform: 'TIKTOK',
      eventSettings: ['Purchase'],
      trackingAllPages: false,
    );
    expect(shouldSend(ttNoGroups, 'Purchase', items), isFalse);

    final tagged = pixel(
      platform: 'TIKTOK',
      eventSettings: ['Purchase'],
      trackingAllPages: false,
      specificTags: ['Summer Sale'],
    );
    expect(
      shouldSend(tagged, 'Purchase', [
        item(tags: ['new', ' summer sale '])
      ]),
      isTrue,
    );
    expect(
      shouldSend(tagged, 'Purchase', [
        item(tags: ['new'])
      ]),
      isFalse,
    );

    final ttAll = pixel(platform: 'TIKTOK', eventSettings: ['Purchase']);
    expect(shouldSend(ttAll, 'Purchase', items), isTrue);

    final nineFb = pixel(eventSettings: eventNames);
    expect(shouldSend(nineFb, 'PageView'), isTrue);
    expect(shouldSend(nineFb, 'Lead'), isFalse);

    final nineFbNoAll = pixel(eventSettings: eventNames, trackingAllPages: false);
    expect(shouldSend(nineFbNoAll, 'PageView'), isTrue);
    expect(shouldSend(nineFbNoAll, 'Search', const []), isTrue);
  });
}
