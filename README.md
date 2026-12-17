# ego_pixel_sdk

Dart/Flutter port of the `external-tracking` SDK. Sends Shopify storefront
events to Meta (CAPI) and TikTok through the external-tracking API. The wire
output (config request, event bodies, hashing, pixel gating) is byte-compatible
with the React Native SDK.

## Usage

```dart
import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';

final tracking = ExternalTracking();

await tracking.init(InitOptions(
  token: 'ext_...............................', // ext_ + 32 chars
  env: 'dev',                                   // or a TrackingEnv(configBaseUrl, eventsUrl)
  app: AppInfo(packageName: 'com.shop.app', version: '2.3.0', build: '45'),
  // Optional. Without storage a new anon id is generated each launch.
  // storage: myKeyValueStorage,
  // Optional. Defaults to a package:http sender; pass a Dio-backed one if wanted.
  // httpSender: myDioSender,
));

tracking.setCustomer(Customer(email: 'a@b.com', customerId: '99'));

// Browsing events
await tracking.pageView(PageViewInput(contentName: 'Home'));
await tracking.viewContent(ProductViewInput(
  variantId: '44012345678901', productId: '8123456789',
  quantity: 1, price: 19.99, currency: 'USD',
));
await tracking.viewCollection(CollectionViewInput(collectionId: '555'));
await tracking.search(SearchInput(query: 'boots'));
await tracking.addToCart(CartInput(value: 19.99, currency: 'USD', items: [line]));
await tracking.viewCart(CartInput(value: 19.99, currency: 'USD', items: [line]));

// Checkout events
await tracking.initiateCheckout(CheckoutInput(checkoutToken: 'ck_1', value: 19.99, items: [line]));
await tracking.addPaymentInfo(CheckoutInput(checkoutToken: 'ck_1', value: 19.99, items: [line]));
await tracking.purchase(PurchaseInput(orderId: '5678901234', value: 19.99, items: [line]));
```

Each event returns `List<SendResult>` — one per pixel that passed `eventSettings`
+ `productGroupIds` / `specificTags` gating. A pixel whose settings omit the
event is skipped (so Facebook and TikTok can differ).

## Notes

- **Token** is an input; the package never hardcodes it. A badly shaped token
  (`ext_` + 32 `[A-Za-z0-9_-]` chars) stops all sending.
- **Timezone.** `timestampLocal` uses the shop timezone from config (device zone
  is a fallback). The host app must call `tz.initializeTimeZones()` (from
  `package:timezone`) once before the first event, or the shop-local timestamp
  falls back to the raw epoch ms.
- **Device values** (`extinfo`, user agent) come from a `DeviceProbe`. Production
  uses `DeviceProbe.current()`; inject your own to supply exact values (e.g. an
  IANA device timezone via `flutter_timezone`).
- **No obfuscation step.** Dart release builds are AOT-compiled native; use
  `flutter build --obfuscate` if needed. The RN SDK's JS-obfuscator stage has no
  Dart equivalent.

## Example / dev E2E

`example/` is a small Flutter app that fires all nine events against the dev
endpoints (init with a token, then one button per event) — the manual dev E2E.

## Tests

```sh
flutter test        # uses the system flutter, not fvm
flutter analyze
```
