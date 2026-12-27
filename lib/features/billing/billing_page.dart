import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';

class BillingPage extends StatefulWidget {
  const BillingPage({super.key});

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  bool _loading = true;
  bool _checkingOut = false;
  String? _error;
  String _search = '';
  List<Map<String, dynamic>> _products = [];
  final Map<String, int> _cart = {};

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await SupabaseService.client
          .from('products')
          .select()
          .eq('is_available', true)
          .order('name_en');
      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load products. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _visibleProducts {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return _products;
    return _products.where((p) {
      return (p['name_en'] ?? '').toString().toLowerCase().contains(query) ||
          (p['name_ml'] ?? '').toString().toLowerCase().contains(query) ||
          (p['sku'] ?? '').toString().toLowerCase().contains(query);
    }).toList();
  }

  double get _total {
    var value = 0.0;
    for (final entry in _cart.entries) {
      final product = _products.firstWhere((p) => p['id'].toString() == entry.key);
      value += ((product['price'] as num?)?.toDouble() ?? 0) * entry.value;
    }
    return double.parse(value.toStringAsFixed(2));
  }

  void _add(Map<String, dynamic> product) {
    final id = product['id'].toString();
    setState(() => _cart[id] = (_cart[id] ?? 0) + 1);
  }

  void _changeQuantity(String id, int delta) {
    setState(() {
      final next = (_cart[id] ?? 0) + delta;
      if (next <= 0) {
        _cart.remove(id);
      } else {
        _cart[id] = next;
      }
    });
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty || _checkingOut) return;
    final method = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Complete bill'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total: ₹${_total.toStringAsFixed(2)}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            const Text('Payment method'),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Cash'),
              onTap: () => Navigator.pop(dialogContext, 'cash'),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_2_outlined),
              title: const Text('UPI'),
              onTap: () => Navigator.pop(dialogContext, 'upi'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (method == null || !mounted) return;

    setState(() => _checkingOut = true);
    try {
      final items = _cart.entries
          .map((entry) => {
                'product_id': entry.key,
                'quantity': entry.value,
              })
          .toList();
      final response = await SupabaseService.client.rpc(
        'create_counter_order',
        params: {
          'p_items': items,
          'p_payment_method': method,
        },
      );
      final sale = Map<String, dynamic>.from(response as Map);
      if (!mounted) return;
      setState(_cart.clear);
      await _loadProducts();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline, color: Colors.green, size: 42),
          title: const Text('Bill saved'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bill No: #${sale['order_number']}'),
              Text('Total: ₹${(sale['total'] as num).toStringAsFixed(2)}'),
              Text('Payment: ${method.toUpperCase()}'),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save bill: ${error.toString()}')),
      );
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartEntries = _cart.entries.toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Counter Billing'),
        actions: [
          IconButton(
            tooltip: 'Refresh products',
            onPressed: _loadProducts,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: 'Search products...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _loadProducts,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Try again'),
                              ),
                            ],
                          ),
                        )
                      : _visibleProducts.isEmpty
                          ? const Center(child: Text('No available products found.'))
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              itemCount: _visibleProducts.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final product = _visibleProducts[index];
                                final id = product['id'].toString();
                                final count = _cart[id] ?? 0;
                                final price = (product['price'] as num?)?.toDouble() ?? 0;
                                return Card(
                                  child: ListTile(
                                    leading: const CircleAvatar(
                                      child: Icon(Icons.local_cafe_outlined),
                                    ),
                                    title: Text((product['name_en'] ?? '').toString()),
                                    subtitle: Text(
                                      '${product['name_ml'] ?? ''}  ·  ₹${price.toStringAsFixed(2)}',
                                    ),
                                    trailing: count == 0
                                        ? IconButton.filled(
                                            onPressed: () => _add(product),
                                            icon: const Icon(Icons.add),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                onPressed: () => _changeQuantity(id, -1),
                                                icon: const Icon(Icons.remove_circle_outline),
                                              ),
                                              Text('$count',
                                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                                              IconButton(
                                                onPressed: () => _changeQuantity(id, 1),
                                                icon: const Icon(Icons.add_circle_outline),
                                              ),
                                            ],
                                          ),
                                  ),
                                );
                              },
                            ),
            ),
            if (cartEntries.isNotEmpty)
              Material(
                elevation: 8,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.shopping_cart_outlined),
                          const SizedBox(width: 8),
                          Text('${cartEntries.length} product types · ${cartEntries.fold<int>(0, (sum, e) => sum + e.value)} items'),
                          const Spacer(),
                          Text('₹${_total.toStringAsFixed(2)}',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _checkingOut ? null : _checkout,
                          icon: _checkingOut
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.receipt_long_outlined),
                          label: Text(_checkingOut ? 'Saving bill...' : 'Checkout'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
