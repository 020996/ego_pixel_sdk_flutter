import 'package:flutter/material.dart';
import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';

void main() => runApp(const MyApp());

// Sample dev product used by every event below.
const sampleVariantId = '48831711674596';
const sampleProductId = '9017275646180';
const samplePrice = 19.99;
const sampleName = 'Test product';
const sampleTags = ['new', 'variant'];

LineItem get sampleLine => LineItem(
      variantId: sampleVariantId,
      productId: sampleProductId,
      quantity: 1,
      price: samplePrice,
      name: sampleName,
      tags: sampleTags,
    );

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'External tracking SDK',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final tracking = ExternalTracking();
  final tokenCtrl =
      TextEditingController(text: 'ext_isRs7g83SYzWJN8I5EsTGRd_nwfgiCPc');
  final orderIdCtrl = TextEditingController(text: '5678901234');
  // Editable product fields to test shouldSend gating against a pixel with
  // trackingAllPages=false (match vs non-match productGroupIds / specificTags).
  final productIdCtrl = TextEditingController(text: sampleProductId);
  final tagsCtrl = TextEditingController(text: 'new,variant');
  late final String ckToken;
  final log = <String>[];

  @override
  void initState() {
    super.initState();
    ckToken = 'ck_${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  void dispose() {
    tokenCtrl.dispose();
    orderIdCtrl.dispose();
    productIdCtrl.dispose();
    tagsCtrl.dispose();
    super.dispose();
  }

  // Product ID + comma-split tags from the editable fields.
  String get _productId => productIdCtrl.text.trim();

  List<String> get _tags => tagsCtrl.text
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  // Line built from the editable fields (gating events only).
  LineItem get _fieldLine => LineItem(
        variantId: sampleVariantId,
        productId: _productId,
        quantity: 1,
        price: samplePrice,
        name: sampleName,
        tags: _tags,
      );

  String _stamp() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
  }

  void _log(String line) =>
      setState(() => log.insert(0, '[${_stamp()}] $line'));

  void _logResults(String event, List<SendResult> results) {
    if (results.isEmpty) {
      _log('$event: (no pixels)');
      return;
    }
    for (final r in results) {
      _log('$event: ${r.platform.name.toUpperCase()} ${r.pixelId} -> ${r.status}');
    }
  }

  Future<void> _run(
      String event, Future<List<SendResult>> Function() fn) async {
    try {
      _logResults(event, await fn());
    } catch (e) {
      _log('$event ERROR: $e');
    }
  }

  Future<void> _init() async {
    try {
      await tracking.init(InitOptions(
        token: tokenCtrl.text.trim(),
        env: 'dev',
        app: AppInfo(
          packageName: 'com.opusecom.external',
          version: '1.0.0',
          build: '1',
        ),
      ));
      final c = tracking.config;
      if (c == null) {
        _log('Init done, but config is null');
      } else {
        _log('Config: shop=${c.shop} currency=${c.currency} '
            'tz=${c.timezone} pixels=${c.pixels.length} '
            'appEnabled=${c.appEnabled}');
      }
    } catch (e) {
      _log('Init ERROR: $e');
    }
  }

  void _setCustomer() {
    try {
      tracking.setCustomer(Customer(
        email: 'a@b.com',
        phone: '+84 912 345 678',
        firstName: 'An',
        country: 'us',
        customerId: '99',
      ));
      _log('customer set');
    } catch (e) {
      _log('setCustomer ERROR: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('External tracking SDK')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: tokenCtrl,
                  decoration: const InputDecoration(
                    labelText: 'SDK token',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _init,
                  child: const Text('1. Init + load config'),
                ),
                ElevatedButton(
                  onPressed: _setCustomer,
                  child: const Text('2. Set customer (optional)'),
                ),
                const _SectionTitle('Browsing events'),
                TextField(
                  controller: productIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product ID (gating)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tags (comma-separated, gating)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                _EventButton(
                  'PageView',
                  () => _run(
                    'PageView',
                    () => tracking.pageView(PageViewInput(
                      contentName: 'Home',
                      url: 'https://lab-store.myshopify.com/',
                    )),
                  ),
                ),
                _EventButton(
                  'ViewContent',
                  () => _run(
                    'ViewContent',
                    () => tracking.viewContent(ProductViewInput(
                      variantId: sampleVariantId,
                      productId: _productId,
                      quantity: 1,
                      price: samplePrice,
                      name: sampleName,
                      tags: _tags,
                      currency: 'USD',
                    )),
                  ),
                ),
                _EventButton(
                  'ViewCollection',
                  () => _run(
                    'ViewCollection',
                    () => tracking.viewCollection(CollectionViewInput(
                      collectionId: '555',
                      collectionName: 'Winter',
                    )),
                  ),
                ),
                _EventButton(
                  'Search',
                  () => _run(
                    'Search',
                    () => tracking.search(SearchInput(query: 'boots')),
                  ),
                ),
                _EventButton(
                  'AddToCart',
                  () => _run(
                    'AddToCart',
                    () => tracking.addToCart(CartInput(
                      value: samplePrice,
                      currency: 'USD',
                      items: [_fieldLine],
                    )),
                  ),
                ),
                _EventButton(
                  'ViewCart',
                  () => _run(
                    'ViewCart',
                    () => tracking.viewCart(CartInput(
                      value: samplePrice,
                      currency: 'USD',
                      items: [_fieldLine],
                    )),
                  ),
                ),
                const _SectionTitle('Checkout events'),
                Text(
                  'Checkout token: $ckToken',
                  style:
                      const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                const SizedBox(height: 8),
                _EventButton(
                  'InitiateCheckout',
                  () => _run(
                    'InitiateCheckout',
                    () => tracking.initiateCheckout(CheckoutInput(
                      checkoutToken: ckToken,
                      value: samplePrice,
                      currency: 'USD',
                      items: [sampleLine],
                    )),
                  ),
                ),
                _EventButton(
                  'AddPaymentInfo',
                  () => _run(
                    'AddPaymentInfo',
                    () => tracking.addPaymentInfo(CheckoutInput(
                      checkoutToken: ckToken,
                      value: samplePrice,
                      currency: 'USD',
                      items: [sampleLine],
                    )),
                  ),
                ),
                const _SectionTitle('Purchase'),
                TextField(
                  controller: orderIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Order ID',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                _EventButton(
                  'Purchase',
                  () => _run(
                    'Purchase',
                    () => tracking.purchase(PurchaseInput(
                      orderId: orderIdCtrl.text.trim(),
                      value: samplePrice,
                      currency: 'USD',
                      items: [sampleLine],
                    )),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Container(
            height: 200,
            width: double.infinity,
            color: Colors.black87,
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: log.length,
              itemBuilder: (_, i) => Text(
                log[i],
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Colors.greenAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _EventButton extends StatelessWidget {
  const _EventButton(this.label, this.onPressed);

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(onPressed: onPressed, child: Text(label)),
      ),
    );
  }
}
