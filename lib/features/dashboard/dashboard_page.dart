import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';
import '../products/products_page.dart';
import '../billing/billing_page.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.role});

  final String role;

  Future<void> _logout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, size: 30),
        title: const Text('Log out of T Shop?'),
        content: const Text(
          'You will be signed out of this device and returned to the login screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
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
          const SnackBar(
            content: Text('Logout failed. Check your connection and try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('T Shop'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () {},
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              role == 'cook' ? 'Cook workspace' : 'Shop overview',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              role == 'cook' ? 'Manage products, prices and stock.' : 'Welcome to your tea shop management app.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.inventory_2_outlined),
                ),
                title: const Text('Product management'),
                subtitle: const Text('Add products, categories, prices and stock'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProductsPage()),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            if (role == 'admin')
              Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.point_of_sale_outlined),
                ),
                title: const Text('Counter billing / POS'),
                subtitle: const Text('Create bills and record Cash or UPI payments'),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BillingPage()),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            if (role == 'admin')
              const Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _SummaryCard(
                  title: "Today's sales",
                  value: '₹0.00',
                  icon: Icons.currency_rupee,
                ),
                _SummaryCard(
                  title: 'Orders',
                  value: '0',
                  icon: Icons.receipt_long_outlined,
                ),
                _SummaryCard(
                  title: 'Products',
                  value: '0',
                  icon: Icons.inventory_2_outlined,
                ),
                _SummaryCard(
                  title: 'Expenses',
                  value: '₹0.00',
                  icon: Icons.payments_outlined,
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (role == 'admin')
              Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Getting started',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your T Shop workspace is ready. Product management, '
                      'counter billing, orders, inventory and reports will '
                      'be added in the next development steps.',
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
