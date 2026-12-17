// Models and typedefs, a 1-1 port of the RN SDK `types.ts`.

/// The nine wire event names. Kept as plain strings to match the wire exactly.
const eventNames = <String>[
  'PageView',
  'ViewContent',
  'ViewCollection',
  'Search',
  'AddToCart',
  'ViewCart',
  'InitiateCheckout',
  'AddPaymentInfo',
  'Purchase',
];

enum Platform { facebook, tiktok }

class PixelConfig {
  const PixelConfig({
    required this.name,
    required this.pixelId,
    required this.platform,
    required this.enableConversionsAPI,
    required this.testEventCode,
    required this.eventSettings,
    required this.customerInfoParameters,
    required this.trackingAllPages,
    required this.productGroupIds,
    required this.specificTags,
  });

  factory PixelConfig.fromJson(Map<String, dynamic> json) => PixelConfig(
        name: json['name'] as String? ?? '',
        pixelId: json['pixelId'] as String? ?? '',
        platform:
            json['platform'] == 'TIKTOK' ? Platform.tiktok : Platform.facebook,
        enableConversionsAPI: json['enableConversionsAPI'] as bool? ?? false,
        testEventCode: json['testEventCode'] as String?,
        eventSettings: _stringList(json['eventSettings']),
        customerInfoParameters: _stringList(json['customerInfoParameters']),
        trackingAllPages: json['trackingAllPages'] as bool? ?? false,
        productGroupIds: _stringList(json['productGroupIds']),
        specificTags: _stringList(json['specificTags']),
      );

  final String name;
  final String pixelId;
  final Platform platform;
  final bool enableConversionsAPI;
  final String? testEventCode;
  final List<String> eventSettings;
  final List<String> customerInfoParameters;
  final bool trackingAllPages;
  final List<String> productGroupIds;
  final List<String> specificTags;
}

class TrackingConfig {
  const TrackingConfig({
    required this.shop,
    required this.currency,
    required this.timezone,
    required this.appEnabled,
    required this.pixels,
  });

  factory TrackingConfig.fromJson(Map<String, dynamic> json) => TrackingConfig(
        shop: json['shop'] as String? ?? '',
        currency: json['currency'] as String?,
        timezone: json['timezone'] as String?,
        appEnabled: json['appEnabled'] as bool? ?? false,
        pixels: (json['pixels'] as List<dynamic>? ?? const [])
            .map((e) => PixelConfig.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  final String shop;
  final String? currency;
  final String? timezone;
  final bool appEnabled;
  final List<PixelConfig> pixels;
}

/// Raw (unhashed) customer data. The SDK normalizes and hashes it.
class Customer {
  const Customer({
    this.email,
    this.phone,
    this.firstName,
    this.lastName,
    this.city,
    this.state,
    this.zip,
    this.country,
    this.customerId,
  });

  final String? email;

  /// Digits with country code, e.g. +84 912 345 678.
  final String? phone;
  final String? firstName;
  final String? lastName;
  final String? city;

  /// State / province code, e.g. NY.
  final String? state;
  final String? zip;

  /// 2-letter country code, e.g. US.
  final String? country;

  /// Shopify customer ID, numeric or gid://shopify/Customer/...
  final Object? customerId;
}

class Consent {
  const Consent({this.marketing, this.analytics});

  /// 'FULL' | 'NO_PII' | 'BLOCKED'.
  final String? marketing;
  final bool? analytics;

  Map<String, dynamic> toJson() => {
        if (marketing != null) 'marketing': marketing,
        if (analytics != null) 'analytics': analytics,
      };
}

class LineItem {
  const LineItem({
    required this.variantId,
    required this.productId,
    required this.quantity,
    required this.price,
    this.name,
    this.tags,
    this.url,
  });

  /// Shopify variant ID, numeric or gid.
  final Object variantId;

  /// Shopify product ID, numeric or gid.
  final Object productId;
  final int quantity;

  /// Unit price. The SDK sends unit price x quantity as item_price.
  final num price;
  final String? name;

  /// Shopify product tags, needed for pixels that track only specificTags.
  final List<String>? tags;

  /// Product URL on the shop domain (TikTok page.url).
  final String? url;
}

class CartInput {
  const CartInput({required this.value, this.currency, required this.items});

  /// Cart total.
  final num value;

  /// Defaults to the shop currency from config.
  final String? currency;
  final List<LineItem> items;
}

class CheckoutInput extends CartInput {
  const CheckoutInput({
    required super.value,
    super.currency,
    required super.items,
    required this.checkoutToken,
  });

  /// Shopify checkout / cart token. Used for the InitiateCheckout and
  /// AddPaymentInfo event_id.
  final String checkoutToken;
}

class PurchaseInput extends CartInput {
  const PurchaseInput({
    required super.value,
    super.currency,
    required super.items,
    required this.orderId,
  });

  /// Shopify order ID, numeric or gid.
  final Object orderId;
}

class PageViewInput {
  const PageViewInput({this.contentName, this.url});

  /// Page title or name.
  final String? contentName;

  /// Page URL on the shop domain (TikTok page.url).
  final String? url;
}

class ProductViewInput extends LineItem {
  const ProductViewInput({
    required super.variantId,
    required super.productId,
    required super.quantity,
    required super.price,
    super.name,
    super.tags,
    super.url,
    this.currency,
  });

  /// Defaults to the shop currency from config.
  final String? currency;
}

class SearchInput {
  const SearchInput({required this.query});

  final String query;
}

class CollectionViewInput {
  const CollectionViewInput({
    required this.collectionId,
    this.collectionName,
    this.url,
  });

  final Object collectionId;
  final String? collectionName;
  final String? url;
}

class AppInfo {
  const AppInfo({
    required this.packageName,
    required this.version,
    required this.build,
    this.name,
  });

  /// Bundle ID / application ID, e.g. com.shop.app.
  final String packageName;

  /// Short version, e.g. 2.3.0.
  final String version;

  /// Build number, e.g. 45.
  final String build;

  /// Name used in the user agent. Defaults to packageName.
  final String? name;
}

/// AsyncStorage-compatible key-value store (injected by the app).
abstract class KeyValueStorage {
  Future<String?> getItem(String key);
  Future<void> setItem(String key, String value);
}

/// Minimal HTTP reply the [HttpSender] returns.
class HttpReply {
  const HttpReply({required this.status, required this.body});

  final int status;
  final String body;
}

/// Injected HTTP transport. The app can pass a Dio-backed sender; the default
/// is a `package:http` sender.
typedef HttpSender = Future<HttpReply> Function(
  String url, {
  required String method,
  required Map<String, String> headers,
  String? body,
});

/// Endpoint pair. Pass the string `'dev'` to [InitOptions.env] for the built-in
/// dev endpoints, or a [TrackingEnv] for custom URLs.
class TrackingEnv {
  const TrackingEnv({required this.configBaseUrl, required this.eventsUrl});

  final String configBaseUrl;
  final String eventsUrl;

  static const dev = TrackingEnv(
    configBaseUrl: 'https://dev-api.opusecom.co',
    eventsUrl:
        'https://h1t6l4bwkk.execute-api.us-east-1.amazonaws.com/dev/external-tracking',
  );
}

class InitOptions {
  const InitOptions({
    required this.token,
    this.env = 'dev',
    required this.app,
    this.storage,
    this.httpSender,
    this.deviceModel,
    this.debug = false,
  });

  /// ext_... token from the pixel app -> External tracking -> SDK token.
  final String token;

  /// `'dev'` for the built-in dev endpoints, or a [TrackingEnv].
  final Object env;
  final AppInfo app;

  /// Persists the install ID (anon_id). Without it a new ID is made every launch.
  final KeyValueStorage? storage;

  /// Defaults to a `package:http` sender.
  final HttpSender? httpSender;

  /// iOS model ID such as iPhone15,2. Android reads it from the OS.
  final String? deviceModel;
  final bool debug;
}

class SendResult {
  const SendResult({
    required this.pixelId,
    required this.platform,
    required this.status,
  });

  final String pixelId;
  final Platform platform;

  /// HTTP status (int), or the string `'network_error'` after all retries.
  final Object status;
}

class DeviceInfo {
  const DeviceInfo({
    required this.os,
    required this.extinfo,
    required this.userAgent,
  });

  /// 'ios' or 'android'.
  final String os;
  final List<String> extinfo;
  final String userAgent;
}

List<String> _stringList(Object? value) =>
    (value as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
