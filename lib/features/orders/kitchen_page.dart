import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';

class KitchenPage extends StatefulWidget {
  const KitchenPage({super.key});

  @override
  State<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends State<KitchenPage> {
  bool _loading = true;
  String? _error;
  final Set<String> _updating = {};
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await SupabaseService.client
          .from('orders')
          .select('*, order_items(*)')
          .inFilter('status', ['pending', 'preparing'])
          .order('created_at');
      if (!mounted) return;
      setState(() {
        _orders = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load Kitchen orders. Check the connection and try again.';
        _loading = false;
      });
    }
  }

  Future<void> _setStatus(String id, String status) async {
    setState(() => _updating.add(id));
    try {
      await SupabaseService.client.rpc('update_kitchen_order_status', params: {
        'p_order_id': id,
        'p_status': status,
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(status == 'ready' ? 'Order marked Ready.' : 'Order moved to Preparing.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update order: ${error.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _updating.remove(id));
    }
  }

  String _typeLabel(Map<String, dynamic> order) {
    switch (order['order_type']) {
      case 'dine_in': return 'Dine-in · Table ${order['table_number'] ?? '-'}';
      case 'takeaway': return 'Parcel / Takeaway';
      case 'delivery': return 'Delivery';
      default: return 'Counter';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kitchen Orders'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh orders'),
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
              child: _orders.isEmpty
                ? ListView(children: const [
                    SizedBox(height: 140),
                    Center(child: Icon(Icons.restaurant, size: 48)),
                    SizedBox(height: 12),
                    Center(child: Text('No pending Kitchen orders.')),
                  ])
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      final id = order['id'].toString();
                      final status = (order['status'] ?? 'pending').toString();
                      final items = (order['order_items'] as List? ?? const []);
                      final isBusy = _updating.contains(id);
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text('Order #${order['order_number']}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
                              Chip(label: Text(status.toUpperCase())),
                            ]),
                            Text(_typeLabel(order), style: Theme.of(context).textTheme.titleMedium),
                            if ((order['customer_name'] ?? '').toString().isNotEmpty)
                              Text('Customer: ${order['customer_name']}'),
                            if (order['order_type'] == 'delivery') ...[
                              Text('Phone: ${order['customer_phone'] ?? '-'}'),
                              Text('Address: ${order['delivery_address'] ?? '-'}'),
                            ],
                            const Divider(height: 22),
                            ...items.map((item) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(children: [
                                Expanded(child: Text((item['product_name'] ?? '').toString())),
                                Text('× ${item['quantity']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ]),
                            )),
                            if ((order['notes'] ?? '').toString().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text('Note: ${order['notes']}'),
                            ],
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: isBusy ? null : () => _setStatus(id, status == 'pending' ? 'preparing' : 'ready'),
                                icon: isBusy
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                  : Icon(status == 'pending' ? Icons.play_arrow : Icons.check_circle_outline),
                                label: Text(isBusy ? 'Updating...' : status == 'pending' ? 'Start preparing' : 'Mark Ready'),
                              ),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
            ),
    );
  }
}
