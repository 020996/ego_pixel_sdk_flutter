// Port of the RN SDK `payload.ts`: id/time helpers, pixel gating, and the
// per-pixel request body. Behaviour is byte-for-byte with the RN SDK.

import 'package:timezone/timezone.dart' as tz;

import 'sha256.dart';
import 'types.dart';

/// Base of event_id: stable for checkout (checkoutToken / orderId), unique
/// otherwise.
class EventInput {
  EventInput({
    required this.eventName,
    required this.idBase,
    this.orderId,
    this.value,
    this.currency,
    this.items,
    this.searchString,
    this.contentName,
    this.collectionId,
    this.collectionName,
  });

  final String eventName;
  final String idBase;
  final Object? orderId;
  final num? value;
  final String? currency;
  final List<LineItem>? items;
  final String? searchString;
  final String? contentName;
  final Object? collectionId;
  final String? collectionName;
}

class Context {
  Context({
    required this.config,
    required this.device,
    required this.customer,
    required this.anonId,
    required this.advertiserTracking,
    required this.now,
    required this.actionId,
    this.consent,
    this.advertisingId,
    this.ttclid,
  });

  final TrackingConfig config;
  final DeviceInfo device;
  final Customer customer;
  final String anonId;
  final Consent? consent;
  final bool advertiserTracking;
  final String? advertisingId;
  final String? ttclid;
  final int now;
  final String actionId;
}

/// gid://shopify/Product/123 becomes "123"; numbers pass through.
String numericId(Object id) {
  final s = id.toString();
  final afterSlash = s.substring(s.lastIndexOf('/') + 1);
  return afterSlash.split('?').first;
}

/// Shop wall-clock time written as if it were UTC, in ms.
int localWallClockMs(int ms, String timeZone) {
  try {
    final location = tz.getLocation(timeZone);
    final local = tz.TZDateTime.fromMillisecondsSinceEpoch(location, ms);
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
      local.millisecond,
    ).millisecondsSinceEpoch;
  } catch (_) {
    return ms;
  }
}

String _tagKey(String t) => t.trim().toLowerCase();

/// eventSettings gates every event. trackingAllPages false then filters product
/// events by productGroupIds / specificTags.
bool shouldSend(
  PixelConfig pixel,
  String eventName, [
  List<LineItem> items = const [],
]) {
  if (!pixel.eventSettings.contains(eventName)) return false;
  if (pixel.trackingAllPages || items.isEmpty) return true;
  final products = pixel.productGroupIds.map(numericId).toSet();
  final tags = pixel.specificTags.map(_tagKey).toSet();
  return items.any((i) =>
      products.contains(numericId(i.productId)) ||
      (i.tags ?? const []).any((t) => tags.contains(_tagKey(t))));
}

/// Normalized + hashed PII keyed by customerInfoParameters names.
Map<String, String> hashedCustomer(Customer c) {
  String? lower(String? v) {
    if (v == null) return null;
    final t = v.trim().toLowerCase();
    return t.isEmpty ? null : t;
  }

  String? digits(String? v) {
    if (v == null) return null;
    final d = v.replaceAll(RegExp(r'\D'), '');
    return d.isEmpty ? null : d;
  }

  String? zip(String? v) {
    if (v == null) return null;
    final z = v.replaceAll(RegExp(r'\s'), '').toLowerCase();
    return z.isEmpty ? null : z;
  }

  final raw = <String, String?>{
    'email': lower(c.email),
    'phone': digits(c.phone),
    'first_name': lower(c.firstName),
    'last_name': lower(c.lastName),
    'city': lower(c.city),
    'state': lower(c.state),
    'zip': zip(c.zip),
    'country': lower(c.country),
    'external_id': c.customerId != null ? numericId(c.customerId!) : null,
  };
  final out = <String, String>{};
  raw.forEach((k, v) {
    if (v != null && v.isNotEmpty) out[k] = sha256Hex(v);
  });
  return out;
}

const _fbKeys = <String, String>{
  'email': 'em',
  'phone': 'ph',
  'first_name': 'fn',
  'last_name': 'ln',
  'city': 'ct',
  'state': 'st',
  'zip': 'zp',
  'country': 'country',
};

/// JS `Math.round(n*100)/100`, returning an int when whole so the wire JSON
/// stays `350` rather than `350.0`.
num _round2(num n) {
  final r = (n * 100).round() / 100;
  return r == r.roundToDouble() ? r.toInt() : r;
}

String? _firstUrl(List<LineItem>? items) {
  if (items == null) return null;
  for (final i in items) {
    if (i.url != null) return i.url;
  }
  return null;
}

/// custom_data per event: products carry content_ids/contents/value, Search
/// carries search_string, ViewCollection a product_group.
Map<String, dynamic> _customData(
  EventInput input,
  String? cfgCurrency,
  bool withName,
) {
  final items = input.items ?? const <LineItem>[];
  final cd = <String, dynamic>{};
  if (input.contentName != null) cd['content_name'] = input.contentName;
  if (input.searchString != null) cd['search_string'] = input.searchString;

  if (input.eventName == 'ViewCollection') {
    cd['content_type'] = 'product_group';
    if (input.collectionId != null) {
      cd['content_ids'] = [numericId(input.collectionId!)];
    }
    if (input.collectionName != null) {
      cd['content_category'] = input.collectionName;
    }
  } else if (items.isNotEmpty) {
    cd['content_type'] = 'product';
    cd['content_ids'] = items.map((i) => numericId(i.variantId)).toList();
    cd['contents'] = items
        .map((i) => <String, dynamic>{
              'id': numericId(i.variantId),
              'product_id': numericId(i.productId),
              'quantity': i.quantity,
              'item_price': _round2(i.price * i.quantity),
              if (withName && i.name != null) 'name': i.name,
            })
        .toList();
    cd['num_items'] = items.fold<int>(0, (n, i) => n + i.quantity);
  }
  if (input.value != null) {
    cd['value'] = input.value;
    final cur = input.currency ?? cfgCurrency;
    if (cur != null) cd['currency'] = cur;
  }
  if (input.eventName == 'Purchase' && input.orderId != null) {
    cd['order_id'] = input.orderId;
  }
  return cd;
}

/// Request body for one pixel, per the external-tracking integration doc.
Map<String, dynamic> buildBody(
  PixelConfig pixel,
  EventInput input,
  Context ctx,
) {
  final timezone = ctx.config.timezone ?? ctx.device.extinfo.last;
  final allowed = pixel.customerInfoParameters.toSet();
  final pii = hashedCustomer(ctx.customer)
      .entries
      .where((e) => allowed.contains(e.key))
      .toList();
  final countryTrim = ctx.customer.country?.trim().toUpperCase();
  final countryRaw =
      (countryTrim == null || countryTrim.isEmpty) ? null : countryTrim;
  final isTikTok = pixel.platform == Platform.tiktok;

  final head = <String, dynamic>{
    if (isTikTok) 'platform': 'tiktok',
    'pixelId': pixel.pixelId,
    if (pixel.testEventCode != null) 'testEventCode': pixel.testEventCode,
    'timestamp': ctx.now,
    'timezone': timezone,
    'timestampLocal': localWallClockMs(ctx.now, timezone),
    'actionId': ctx.actionId,
    if (isTikTok) ...{'ttclid': ctx.ttclid, 'ttp': null},
    if (ctx.consent != null) 'consent': ctx.consent!.toJson(),
  };
  final event = <String, dynamic>{
    'event_name': input.eventName,
    'event_time': ctx.now ~/ 1000,
    'event_id': '${input.idBase}_${input.eventName}',
    'action_source': 'app',
  };

  if (isTikTok) {
    final user = <String, dynamic>{'user_agent': ctx.device.userAgent};
    for (final e in pii) {
      if (e.key == 'email' || e.key == 'phone' || e.key == 'external_id') {
        user[e.key] = e.value;
      }
    }
    return <String, dynamic>{
      ...head,
      'data': [
        <String, dynamic>{
          ...event,
          'event_source_url':
              _firstUrl(input.items) ?? 'https://${ctx.config.shop}',
          'user_data': user,
          'custom_data': _customData(input, ctx.config.currency, true),
          'country_raw': ?countryRaw,
        },
      ],
    };
  }

  final user = <String, dynamic>{
    'client_user_agent': ctx.device.userAgent,
    'anon_id': ctx.anonId,
  };
  for (final e in pii) {
    if (e.key == 'external_id') {
      user['external_id'] = [e.value];
    } else {
      user[_fbKeys[e.key]!] = e.value;
    }
  }
  if (ctx.advertiserTracking && ctx.advertisingId != null) {
    user['madid'] = ctx.advertisingId;
  }
  return <String, dynamic>{
    ...head,
    'data': [
      <String, dynamic>{
        ...event,
        'app_data': {
          'advertiser_tracking_enabled': ctx.advertiserTracking,
          'application_tracking_enabled': true,
          'extinfo': ctx.device.extinfo,
        },
        'user_data': user,
        'custom_data': _customData(input, ctx.config.currency, false),
        'country_raw': ?countryRaw,
      },
    ],
  };
}
