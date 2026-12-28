import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';
import '../products/products_page.dart';
import '../billing/billing_page.dart';
import '../orders/waiter_orders_page.dart';
import '../orders/kitchen_page.dart';
import '../reports/sales_report_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.role});

  final String role;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Timer? _refreshTimer;
  bool _summaryLoading = true;
  double _todaySales = 0;
  int _todayOrders = 0;
  int _productCount = 0;
  double _todayExpenses = 0;

  @override
  void initState() {
    super.initState();
    if (widget.role == 'admin') {
      _loadSummary();
      _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadSummary());
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    if (_summaryLoading && _todayOrders != 0) return;
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
      final end = DateTime(now.year, now.month, now.day).add(const Duration(days: 1)).toUtc().toIso8601String();
      final results = await Future.wait([
        SupabaseService.client.from('orders').select('id,total,status').gte('created_at', start).lt('created_at', end),
        SupabaseService.client.from('products').select('id'),
        SupabaseService.client.from('expenses').select('amount').gte('created_at', start).lt('created_at', end),
      ]);

      final orders = List<Map<String, dynamic>>.from(results[0]);
      final products = List<Map<String, dynamic>>.from(results[1]);
      final expenses = List<Map<String, dynamic>>.from(results[2]);
      final completedOrders = orders.where((order) => order['status'] == 'completed');
      final sales = completedOrders.fold<double>(
        0,
        (sum, order) => sum + ((order['total'] as num?)?.toDouble() ?? 0),
      );
      final expenseTotal = expenses.fold<double>(
        0,
        (sum, expense) => sum + ((expense['amount'] as num?)?.toDouble() ?? 0),
      );

      if (!mounted) return;
      setState(() {
        _todaySales = sales;
        _todayOrders = orders.where((order) => order['status'] != 'cancelled').length;
        _productCount = products.length;
        _todayExpenses = expenseTotal;
        _summaryLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _summaryLoading = false);
    }
  }

  Future<void> _logout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, size: 30),
        title: const Text('Log out of T Shop?'),
        content: const Text('You will be signed out of this device and returned to the login screen.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Log out'),
          ),
        ],
      ),
    );
    if (shouldLogout != true || !context.mounted) return;
    try {
      await SupabaseService.signOut();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logout failed. Check your connection and try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.role == 'admin';
    final isCook = widget.role == 'cook';
    final isWaiter = widget.role == 'waiter';
    return Scaffold(
      appBar: AppBar(
        title: const Text('T Shop'),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Refresh summary',
              onPressed: _loadSummary,
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(tooltip: 'Log out', onPressed: () => _logout(context), icon: const Icon(Icons.logout_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              isCook ? 'Cook workspace' : isWaiter ? 'Waiter workspace' : 'Shop overview',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              isCook ? 'Manage products and prepare incoming orders.' :
              isWaiter ? 'Take orders and follow their Kitchen status.' :
              'Welcome to your tea shop management app.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            if (isAdmin) ...[
              Text('Today at a glance', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 600 ? 4 : 2;
                  return GridView.count(
                    crossAxisCount: columns,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: columns == 2 ? 1.65 : 1.45,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _SummaryCard(title: "Today's sales", value: _money(_todaySales), icon: Icons.currency_rupee_rounded, loading: _summaryLoading),
                      _SummaryCard(title: "Today's orders", value: '$_todayOrders', icon: Icons.receipt_long_outlined, loading: _summaryLoading),
                      _SummaryCard(title: 'Products', value: '$_productCount', icon: Icons.inventory_2_outlined, loading: _summaryLoading),
                      _SummaryCard(title: "Today's expenses", value: _money(_todayExpenses), icon: Icons.payments_outlined, loading: _summaryLoading),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
            if (isAdmin || isCook)
              _DashboardTile(
                icon: Icons.inventory_2_outlined,
                title: 'Product management',
                subtitle: 'Add products, categories, prices and stock',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProductsPage())).then((_) => _loadSummary()),
              ),
            if (isCook || isAdmin) ...[
              const SizedBox(height: 12),
              _DashboardTile(
                icon: Icons.restaurant_menu,
                title: 'Kitchen orders',
                subtitle: 'View incoming orders and update preparation status',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KitchenPage())).then((_) => _loadSummary()),
              ),
            ],
            if (isWaiter) ...[
              _DashboardTile(
                icon: Icons.add_shopping_cart,
                title: 'Take an order',
                subtitle: 'Dine-in, Parcel / Takeaway and Delivery',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WaiterOrdersPage())),
              ),
            ],
            if (isAdmin) ...[
              const SizedBox(height: 12),
              _DashboardTile(
                icon: Icons.point_of_sale_outlined,
                title: 'Counter billing / POS',
                subtitle: 'Create bills and record Cash or UPI payments',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BillingPage())).then((_) => _loadSummary()),
              ),
              const SizedBox(height: 12),
              _DashboardTile(
                icon: Icons.analytics_outlined,
                title: 'Sales Report & Daily Closing',
                subtitle: 'Daily sales, Cash / UPI summary and closing',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SalesReportPage())).then((_) => _loadSummary()),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';
}

class _DashboardTile extends StatelessWidget {
  const _DashboardTile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
      onTap: onTap,
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.value, required this.icon, required this.loading});
  final String title;
  final String value;
  final IconData icon;
  final bool loading;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 21, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 3),
          if (loading)
            const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    ),
  );
}
