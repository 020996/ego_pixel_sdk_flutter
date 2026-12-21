// Port of the RN SDK `index.ts`: init / getConfig / send / track plus the
// public `ExternalTracking` class. HTTP and storage are injected.

import 'dart:convert';
import 'dart:io' as io;
import 'dart:math';

import 'package:http/http.dart' as http;

import 'device.dart';
import 'payload.dart';
import 'types.dart';

const _configTtlMs = 5 * 60 * 1000;
const _retryDelaysS = [1, 2, 4, 8, 16];
const _timeoutMs = 10000;
const _anonIdKey = 'external_tracking_anon_id';
const _tokenHeader = 'X-Pixel-Token';
const _configPath = '/external-tracking/config';
final _tokenRe = RegExp(r'^ext_[A-Za-z0-9_-]{32}$');

class ExternalTracking {
  ExternalTracking();

  final _rand = Random();

  InitOptions? _opts;
  TrackingEnv _urls = TrackingEnv.dev;
  HttpSender _sender = _defaultSender;
  KeyValueStorage? _storage;
  late DeviceInfo _device;
  String _anonId = '';
  Customer _customer = const Customer();
  Consent? _consent;
  bool _advertiserTracking = io.Platform.isAndroid;
  String? _advertisingId;
  String? _ttclid;
  TrackingConfig? _config;
  int _configAt = 0;
  Future<void>? _configLoading;
  bool _stopped = false;
  Future<void> _ready = Future.value();

  /// Last loaded config, for debugging.
  TrackingConfig? get config => _config;

  /// Call once at app start. Loads the install ID and the pixel config.
  Future<void> init(InitOptions options) {
    _opts = options;
    _urls = options.env is TrackingEnv
        ? options.env as TrackingEnv
        : TrackingEnv.dev;
    _sender = options.httpSender ?? _defaultSender;
    _storage = options.storage;
    _config = null;
    _configAt = 0;
    _stopped = !_tokenRe.hasMatch(options.token);
    _ready = () async {
      _device = readDevice(
        options.app,
        deviceModel: options.deviceModel,
        probe: await DeviceProbe.create(),
      );
      _anonId = await _loadAnonId();
      if (!_stopped) await _getConfig();
    }();
    return _ready;
  }

  /// Raw customer data; pass `Customer()` on logout. Hashed per pixel's
  /// customerInfoParameters at send time.
  void setCustomer(Customer c) => _customer = c;

  /// marketing BLOCKED keeps events in Analytics only; NO_PII strips PII.
  void setConsent(Consent? c) => _consent = c;

  /// iOS: ATT result. advertisingId (IDFA / GAID) is sent only when enabled.
  void setAdvertiserTracking(bool enabled, {String? advertisingId}) {
    _advertiserTracking = enabled;
    _advertisingId = enabled ? advertisingId : null;
  }

  /// TikTok click ID when the app was opened from a TikTok ad link.
  void setTtclid(String? value) => _ttclid = value;

  Future<List<SendResult>> pageView([PageViewInput input = const PageViewInput()]) =>
      _track(EventInput(
        eventName: 'PageView',
        idBase: _eventId(),
        contentName: input.contentName,
      ));

  Future<List<SendResult>> viewContent(ProductViewInput input) =>
      _track(EventInput(
        eventName: 'ViewContent',
        idBase: _eventId(),
        value: input.price * input.quantity,
        currency: input.currency,
        items: [input],
        contentName: input.name,
      ));

  Future<List<SendResult>> viewCollection(CollectionViewInput input) =>
      _track(EventInput(
        eventName: 'ViewCollection',
        idBase: _eventId(),
        collectionId: input.collectionId,
        collectionName: input.collectionName,
      ));

  Future<List<SendResult>> search(SearchInput input) => _track(EventInput(
        eventName: 'Search',
        idBase: _eventId(),
        searchString: input.query,
      ));

  Future<List<SendResult>> addToCart(CartInput input) => _track(EventInput(
        eventName: 'AddToCart',
        idBase: _eventId(),
        value: input.value,
        currency: input.currency,
        items: input.items,
      ));

  Future<List<SendResult>> viewCart(CartInput input) => _track(EventInput(
        eventName: 'ViewCart',
        idBase: _eventId(),
        value: input.value,
        currency: input.currency,
        items: input.items,
      ));

  Future<List<SendResult>> initiateCheckout(CheckoutInput input) =>
      _track(EventInput(
        eventName: 'InitiateCheckout',
        idBase: input.checkoutToken,
        value: input.value,
        currency: input.currency,
        items: input.items,
      ));

  Future<List<SendResult>> addPaymentInfo(CheckoutInput input) =>
      _track(EventInput(
        eventName: 'AddPaymentInfo',
        idBase: input.checkoutToken,
        value: input.value,
        currency: input.currency,
        items: input.items,
      ));

  Future<List<SendResult>> purchase(PurchaseInput input) {
    final orderId = numericId(input.orderId);
    return _track(EventInput(
      eventName: 'Purchase',
      idBase: orderId,
      value: input.value,
      currency: input.currency,
      items: input.items,
      orderId: orderId,
    ));
  }

  // ── internals ──

  String _rand9() {
    const alphabet = '0123456789abcdefghijklmnopqrstuvwxyz';
    return List.generate(9, (_) => alphabet[_rand.nextInt(36)]).join();
  }

  String _eventId() => 'eid_${DateTime.now().millisecondsSinceEpoch}_${_rand9()}';

  String _uuid() {
    const template = 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx';
    final buf = StringBuffer();
    for (final c in template.split('')) {
      if (c == 'x' || c == 'y') {
        final r = _rand.nextInt(16);
        buf.write((c == 'x' ? r : (r & 0x3) | 0x8).toRadixString(16));
      } else {
        buf.write(c);
      }
    }
    return buf.toString();
  }

  Future<String> _loadAnonId() async {
    try {
      final saved = await _storage?.getItem(_anonIdKey);
      if (saved != null && saved.isNotEmpty) return saved;
      final id = _uuid();
      await _storage?.setItem(_anonIdKey, id);
      return id;
    } catch (_) {
      return _uuid();
    }
  }

  Future<void> _loadConfig() async {
    try {
      final res = await _sender(
        '${_urls.configBaseUrl}$_configPath',
        method: 'GET',
        headers: {_tokenHeader: _opts!.token},
      );
      if (res.status == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        _config = TrackingConfig.fromJson(decoded['data'] as Map<String, dynamic>);
        _configAt = DateTime.now().millisecondsSinceEpoch;
      } else if (res.status == 401) {
        _stopped = true;
      }
    } catch (_) {
      // Keep cached config on any error.
    }
  }

  Future<void> _getConfig() {
    if (_config != null &&
        DateTime.now().millisecondsSinceEpoch - _configAt < _configTtlMs) {
      return Future.value();
    }
    return _configLoading ??=
        _loadConfig().whenComplete(() => _configLoading = null);
  }

  /// Retries network errors, 429 and 5xx with 1-2-4-8-16 s backoff, same body.
  Future<Object> _send(Map<String, dynamic> body) async {
    final payload = jsonEncode(body);
    Object last = 'network_error';
    for (var attempt = 0; attempt <= _retryDelaysS.length; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(seconds: _retryDelaysS[attempt - 1]));
      }
      try {
        final res = await _sender(
          _urls.eventsUrl,
          method: 'POST',
          headers: {_tokenHeader: _opts!.token, 'Content-Type': 'application/json'},
          body: payload,
        );
        last = res.status;
        if (res.status == 401 || res.status == 403) _stopped = true;
        if (res.status != 429 && res.status < 500) return last;
      } catch (_) {
        last = 'network_error';
      }
    }
    return last;
  }

  Future<List<SendResult>> _track(EventInput input) async {
    try {
      await _ready;
      if (_opts == null || _stopped) return [];
      await _getConfig();
      final cfg = _config;
      if (_stopped || cfg == null || !cfg.appEnabled) return [];

      final now = DateTime.now().millisecondsSinceEpoch;
      final ctx = Context(
        config: cfg,
        device: _device,
        customer: _customer,
        anonId: _anonId,
        consent: _consent,
        advertiserTracking: _advertiserTracking,
        advertisingId: _advertisingId,
        ttclid: _ttclid,
        now: now,
        actionId: 'aid_${now}_${_rand9()}',
      );
      final pixels = cfg.pixels
          .where((p) => shouldSend(p, input.eventName, input.items ?? const []))
          .toList();
      return await Future.wait(pixels.map((p) async => SendResult(
            pixelId: p.pixelId,
            platform: p.platform,
            status: await _send(buildBody(p, input, ctx)),
          )));
    } catch (_) {
      return [];
    }
  }
}

Future<HttpReply> _defaultSender(
  String url, {
  required String method,
  required Map<String, String> headers,
  String? body,
}) async {
  final client = http.Client();
  try {
    final req = http.Request(method, Uri.parse(url))..headers.addAll(headers);
    if (body != null) req.body = body;
    final streamed =
        await client.send(req).timeout(const Duration(milliseconds: _timeoutMs));
    final res = await http.Response.fromStream(streamed);
    return HttpReply(status: res.statusCode, body: res.body);
  } finally {
    client.close();
  }
}
