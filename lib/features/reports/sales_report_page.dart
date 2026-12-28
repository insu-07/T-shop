import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';

class SalesReportPage extends StatefulWidget {
  const SalesReportPage({super.key});

  @override
  State<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends State<SalesReportPage> {
  bool _loading = true;
  bool _closing = false;
  String? _error;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _history = [];
  Map<String, dynamic>? _todayClosing;

  DateTime get _today => DateTime.now();
  DateTime get _startLocal => DateTime(_today.year, _today.month, _today.day);
  DateTime get _endLocal => _startLocal.add(const Duration(days: 1));
  String get _businessDate => '${_today.year.toString().padLeft(4, '0')}-${_today.month.toString().padLeft(2, '0')}-${_today.day.toString().padLeft(2, '0')}';

  double _amount(Iterable<Map<String, dynamic>> rows, String method) =>
      rows.where((r) => r['payment_method'] == method).fold<double>(
        0, (sum, r) => sum + ((r['total'] as num?)?.toDouble() ?? 0));

  double get _total => _orders.fold<double>(0,
      (sum, r) => sum + ((r['total'] as num?)?.toDouble() ?? 0));
  double get _cash => _amount(_orders, 'cash');
  double get _upi => _amount(_orders, 'upi');
  double get _other => _orders.where((r) => !['cash', 'upi'].contains(r['payment_method']))
      .fold<double>(0, (sum, r) => sum + ((r['total'] as num?)?.toDouble() ?? 0));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final start = _startLocal.toUtc().toIso8601String();
      final end = _endLocal.toUtc().toIso8601String();
      final results = await Future.wait([
        SupabaseService.client.from('orders').select('id,order_number,total,payment_method,created_at')
          .eq('status', 'completed').gte('created_at', start).lt('created_at', end)
          .order('created_at', ascending: false),
        SupabaseService.client.from('daily_closings').select()
          .order('business_date', ascending: false).limit(30),
      ]);
      if (!mounted) return;
      final history = List<Map<String, dynamic>>.from(results[1]);
      setState(() {
        _orders = List<Map<String, dynamic>>.from(results[0]);
        _history = history;
        _todayClosing = history.cast<Map<String, dynamic>?>().firstWhere((r) => r?['business_date'].toString() == _businessDate, orElse: () => null);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = 'Could not load sales report. Check connection and Admin access.'; _loading = false; });
    }
  }

  Future<void> _closeDay() async {
    final controller = TextEditingController(text: _cash.toStringAsFixed(2));
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daily Closing'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Expected cash: ₹${_cash.toStringAsFixed(2)}'),
          const SizedBox(height: 12),
          TextField(controller: controller, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Actual cash counted (₹)', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          const Text('Closing will save today’s sales snapshot. This cannot be repeated for the same date.'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            final value = double.tryParse(controller.text.trim());
            if (value == null || value < 0) return;
            Navigator.pop(ctx, value);
          }, child: const Text('Confirm closing')),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || !mounted) return;
    setState(() => _closing = true);
    try {
      await SupabaseService.client.rpc('close_shop_day', params: {
        'p_business_date': _businessDate,
        'p_cash_counted': amount,
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Daily closing saved successfully.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Daily closing failed: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Future<void> _editClosing() async {
    if (_todayClosing == null) return;
    final controller = TextEditingController(
      text: (( _todayClosing!['cash_counted'] as num?)?.toStringAsFixed(2) ?? '0.00'),
    );
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Daily Closing'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Actual cash counted (₹)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            final value = double.tryParse(controller.text.trim());
            if (value == null || value < 0) return;
            Navigator.pop(ctx, value);
          }, child: const Text('Save changes')),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || !mounted) return;
    setState(() => _closing = true);
    try {
      await SupabaseService.client.rpc('edit_shop_day_closing', params: {
        'p_business_date': _businessDate,
        'p_cash_counted': amount,
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Closing updated. Sales totals were refreshed.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not edit closing: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Future<void> _reopenClosing() async {
    if (_todayClosing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Undo Daily Closing?'),
        content: const Text('This removes only the closing snapshot. Orders and sales records will NOT be deleted. You can close the day again later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep closed')),
          FilledButton.tonal(onPressed: () => Navigator.pop(ctx, true), child: const Text('Undo closing')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _closing = true);
    try {
      await SupabaseService.client.rpc('reopen_shop_day', params: {'p_business_date': _businessDate});
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Closing undone. All orders and sales are safe.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not undo closing: ${e.toString()}')));
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  String _money(dynamic value) => '₹${((value as num?)?.toDouble() ?? 0).toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final closed = _todayClosing != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Sales Report & Daily Closing'), actions: [
        IconButton(onPressed: _loading ? null : _load, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ])))
        : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Today · ${_businessDate}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Completed sales'),
              const SizedBox(height: 4),
              Text(_money(_total), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('${_orders.length} completed orders'),
            ]))),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _metric('Cash', _money(_cash), Icons.payments_outlined)),
              const SizedBox(width: 8),
              Expanded(child: _metric('UPI', _money(_upi), Icons.qr_code_2)),
            ]),
            const SizedBox(height: 8),
            _metric('Other / not recorded', _money(_other), Icons.info_outline),
            const SizedBox(height: 18),
            if (closed) Card(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [Icon(Icons.lock), SizedBox(width: 8), Text('Today is closed', style: TextStyle(fontWeight: FontWeight.bold))]),
              const SizedBox(height: 8),
              Text('Cash counted: ${_money(_todayClosing!['cash_counted'])}'),
              Text('Cash difference: ${_money(_todayClosing!['cash_difference'])}'),
              Text('Closed at: ${DateTime.parse(_todayClosing!['closed_at'].toString()).toLocal()}'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: _closing ? null : _editClosing,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Closing'),
                ),
                OutlinedButton.icon(
                  onPressed: _closing ? null : _reopenClosing,
                  icon: const Icon(Icons.lock_open),
                  label: const Text('Undo / Reopen'),
                ),
              ]),
            ])))
            else SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _closing ? null : _closeDay,
              icon: _closing ? const SizedBox(width: 18,height: 18,child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_clock),
              label: Text(_closing ? 'Closing...' : 'Close Today & Save Report'),
            )),
            const SizedBox(height: 24),
            Text('Today’s completed bills', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (_orders.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No completed sales today.')))
            else ..._orders.map((o) => Card(child: ListTile(
              title: Text('Bill #${o['order_number']}'),
              subtitle: Text('${o['payment_method'].toString().toUpperCase()} · ${DateTime.parse(o['created_at'].toString()).toLocal()}'),
              trailing: Text(_money(o['total']), style: const TextStyle(fontWeight: FontWeight.bold)),
            ))),
            const SizedBox(height: 24),
            Text('Previous daily closings', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (_history.isEmpty) const Text('No previous closing reports.')
            else ..._history.map((r) => Card(child: ExpansionTile(
              title: Text(r['business_date'].toString()),
              subtitle: Text('${r['completed_orders']} orders · ${_money(r['total_sales'])} sales'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                _line('Cash sales', r['cash_sales']),
                _line('UPI sales', r['upi_sales']),
                _line('Other / not recorded', r['other_sales']),
                _line('Cash counted', r['cash_counted']),
                _line('Cash difference', r['cash_difference']),
              ],
            ))),
          ])),
    );
  }

  Widget _metric(String title, String value, IconData icon) => Card(child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon), const SizedBox(height: 8), Text(title, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 3), Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
    ]),
  ));

  Widget _line(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [Expanded(child: Text(label)), Text(_money(value), style: const TextStyle(fontWeight: FontWeight.w600))]),
  );
}
