import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';

class WaiterOrdersPage extends StatefulWidget {
  const WaiterOrdersPage({super.key});

  @override
  State<WaiterOrdersPage> createState() => _WaiterOrdersPageState();
}

class _WaiterOrdersPageState extends State<WaiterOrdersPage> {
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String _orderType = 'dine_in';
  String _search = '';
  String? _lastMessage;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _orders = [];
  final Map<String, int> _cart = {};
  final _table = TextEditingController();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _table.dispose();
    _customer.dispose();
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        SupabaseService.client.from('products').select().eq('is_available', true).order('name_en'),
        SupabaseService.client.from('orders').select('*, order_items(*)').order('created_at', ascending: false).limit(40),
      ]);
      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(results[0]);
        _orders = List<Map<String, dynamic>>.from(results[1]);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load products or orders. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _visibleProducts {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products.where((p) =>
      (p['name_en'] ?? '').toString().toLowerCase().contains(q) ||
      (p['name_ml'] ?? '').toString().toLowerCase().contains(q) ||
      (p['sku'] ?? '').toString().toLowerCase().contains(q)
    ).toList();
  }

  double get _total {
    var total = 0.0;
    for (final entry in _cart.entries) {
      final p = _products.firstWhere((item) => item['id'].toString() == entry.key);
      total += ((p['price'] as num?)?.toDouble() ?? 0) * entry.value;
    }
    return double.parse(total.toStringAsFixed(2));
  }

  void _changeQty(String id, int delta) {
    setState(() {
      final next = (_cart[id] ?? 0) + delta;
      if (next <= 0) {
        _cart.remove(id);
      } else {
        _cart[id] = next;
      }
    });
  }

  Future<void> _sendOrder() async {
    if (_cart.isEmpty || _sending) return;
    if (_orderType == 'dine_in' && _table.text.trim().isEmpty) {
      _message('Enter a table number.');
      return;
    }
    if (_orderType == 'delivery' &&
        (_address.text.trim().isEmpty || _phone.text.trim().isEmpty)) {
      _message('Delivery address and phone number are required.');
      return;
    }

    setState(() => _sending = true);
    try {
      final items = _cart.entries.map((e) => {
        'product_id': e.key,
        'quantity': e.value,
      }).toList();
      final response = await SupabaseService.client.rpc('create_waiter_order', params: {
        'p_items': items,
        'p_order_type': _orderType,
        'p_table_number': _table.text.trim().isEmpty ? null : _table.text.trim(),
        'p_customer_name': _customer.text.trim().isEmpty ? null : _customer.text.trim(),
        'p_customer_phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'p_delivery_address': _address.text.trim().isEmpty ? null : _address.text.trim(),
        'p_notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      });
      final data = Map<String, dynamic>.from(response as Map);
      if (!mounted) return;
      setState(() {
        _cart.clear();
        _table.clear();
        _customer.clear();
        _phone.clear();
        _address.clear();
        _notes.clear();
        _lastMessage = 'Order #${data['order_number']} sent to Kitchen.';
      });
      await _load();
      if (!mounted) return;
      _message(_lastMessage!);
    } catch (error) {
      if (!mounted) return;
      _message('Order could not be sent: ${error.toString()}');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _completeOrder(String id) async {
    final method = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record payment'),
        content: const Text('Choose how the customer paid before completing this order.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'cash'), child: const Text('Cash')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'upi'), child: const Text('UPI')),
        ],
      ),
    );
    if (method == null) return;
    try {
      await SupabaseService.client.rpc('complete_waiter_order', params: {
        'p_order_id': id,
        'p_payment_method': method,
      });
      await _load();
      if (mounted) _message('Order completed · ${method.toUpperCase()} recorded.');
    } catch (error) {
      if (mounted) _message('Could not complete order: ${error.toString()}');
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String _typeLabel(String? type) {
    switch (type) {
      case 'dine_in': return 'Dine-in';
      case 'takeaway': return 'Parcel / Takeaway';
      case 'delivery': return 'Delivery';
      default: return 'Counter';
    }
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'ready': return Colors.green;
      case 'preparing': return Colors.orange;
      case 'completed': return Colors.blueGrey;
      default: return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = _cart.values.fold<int>(0, (sum, v) => sum + v);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Waiter Orders'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh'),
        ],
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
          ? Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
              ]),
            ))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('New order', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _orderType,
                    decoration: const InputDecoration(labelText: 'Order type', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'dine_in', child: Text('Dine-in')),
                      DropdownMenuItem(value: 'takeaway', child: Text('Parcel / Takeaway')),
                      DropdownMenuItem(value: 'delivery', child: Text('Delivery')),
                    ],
                    onChanged: _sending ? null : (v) => setState(() => _orderType = v ?? 'dine_in'),
                  ),
                  if (_orderType == 'dine_in') ...[
                    const SizedBox(height: 10),
                    TextField(controller: _table, decoration: const InputDecoration(labelText: 'Table number *', border: OutlineInputBorder())),
                  ],
                  if (_orderType != 'dine_in') ...[
                    const SizedBox(height: 10),
                    TextField(controller: _customer, decoration: const InputDecoration(labelText: 'Customer name (optional)', border: OutlineInputBorder())),
                  ],
                  if (_orderType == 'delivery') ...[
                    const SizedBox(height: 10),
                    TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number *', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                    TextField(controller: _address, minLines: 2, maxLines: 3, decoration: const InputDecoration(labelText: 'Delivery address *', border: OutlineInputBorder())),
                  ],
                  const SizedBox(height: 10),
                  TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Order note (optional)', border: OutlineInputBorder())),
                  const SizedBox(height: 20),
                  Text('Available products', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(hintText: 'Search products', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  if (_visibleProducts.isEmpty)
                    const Padding(padding: EdgeInsets.all(18), child: Text('No available products.'))
                  else
                    ..._visibleProducts.map((p) {
                      final id = p['id'].toString();
                      final qty = _cart[id] ?? 0;
                      final price = (p['price'] as num?)?.toDouble() ?? 0;
                      return Card(
                        child: ListTile(
                          title: Text((p['name_en'] ?? '').toString()),
                          subtitle: Text('${p['name_ml'] ?? ''}  ·  ₹${price.toStringAsFixed(2)}'),
                          trailing: qty == 0
                            ? IconButton.filled(onPressed: _sending ? null : () => _changeQty(id, 1), icon: const Icon(Icons.add))
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(onPressed: _sending ? null : () => _changeQty(id, -1), icon: const Icon(Icons.remove_circle_outline)),
                                Text('$qty'),
                                IconButton(onPressed: _sending ? null : () => _changeQty(id, 1), icon: const Icon(Icons.add_circle_outline)),
                              ]),
                        ),
                      );
                    }),
                  if (_cart.isNotEmpty) ...[
                    const Divider(height: 28),
                    Row(children: [
                      Text('$cartCount items'),
                      const Spacer(),
                      Text('₹${_total.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    ]),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _sending ? null : _sendOrder,
                        icon: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send),
                        label: Text(_sending ? 'Sending...' : 'Send order to Kitchen'),
                      ),
                    ),
                  ],
                  const Divider(height: 36),
                  Row(children: [
                    Expanded(child: Text('My recent orders', style: Theme.of(context).textTheme.titleLarge)),
                    TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Refresh')),
                  ]),
                  if (_orders.isEmpty)
                    const Text('No orders yet.')
                  else
                    ..._orders.map((o) {
                      final status = (o['status'] ?? 'pending').toString();
                      final items = (o['order_items'] as List? ?? const []);
                      final orderType = (o['order_type'] ?? 'counter').toString();
                      final detail = orderType == 'dine_in'
                        ? 'Table ${o['table_number'] ?? '-'}'
                        : orderType == 'delivery'
                          ? 'Delivery · ${o['customer_phone'] ?? ''}'
                          : 'Parcel / Takeaway';
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text('Order #${o['order_number']} · ${_typeLabel(orderType)}', style: const TextStyle(fontWeight: FontWeight.bold))),
                              Chip(label: Text(status.toUpperCase()), backgroundColor: _statusColor(status).withOpacity(.12)),
                            ]),
                            Text(detail),
                            const SizedBox(height: 4),
                            Text(items.map((i) => '${i['product_name']} × ${i['quantity']}').join(', ')),
                            Text('Total: ₹${((o['total'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}'),
                            if (status == 'ready')
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonal(onPressed: () => _completeOrder(o['id'].toString()), child: const Text('Mark completed')),
                              ),
                          ]),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
