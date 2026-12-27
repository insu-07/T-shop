import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  bool _loading = true;
  String? _error;
  String _search = '';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        SupabaseService.client.from('products').select().order('name_en'),
        SupabaseService.client
            .from('categories')
            .select()
            .eq('is_active', true)
            .order('name_en'),
      ]);
      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(results[0]);
        _categories = List<Map<String, dynamic>>.from(results[1]);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _friendlyError(error);
        _loading = false;
      });
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString();
    if (message.contains('permission') ||
        message.contains('row-level security')) {
      return 'Admin permission is required to manage products.';
    }
    return 'Could not load products. Check your connection and try again.';
  }

  List<Map<String, dynamic>> get _filteredProducts {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return _products;
    return _products.where((product) {
      final nameEn = (product['name_en'] ?? '').toString().toLowerCase();
      final nameMl = (product['name_ml'] ?? '').toString().toLowerCase();
      final sku = (product['sku'] ?? '').toString().toLowerCase();
      return nameEn.contains(query) || nameMl.contains(query) || sku.contains(query);
    }).toList();
  }

  Future<void> _openProductForm({Map<String, dynamic>? product, Map<String, String>? preset}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ProductFormDialog(
        product: product,
        preset: preset,
        categories: _categories,
      ),
    );
    if (result == null) return;

    try {
      final payload = <String, dynamic>{
        'name_en': result['name_en'],
        'name_ml': result['name_ml'],
        'sku': result['sku'],
        'price': result['price'],
        'stock_qty': result['stock_qty'],
        'unit': result['unit'],
        'category_id': result['category_id'],
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (product == null) {
        await SupabaseService.client.from('products').insert(payload);
      } else {
        await SupabaseService.client
            .from('products')
            .update(payload)
            .eq('id', product['id']);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(product == null ? 'Product added.' : 'Product updated.')),
      );
      await _loadData();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Save failed: ${_friendlyError(error)}')),
      );
    }
  }

  Future<void> _openCommonItems() async {
    const groups = <String, List<Map<String, String>>>{
      'Hot Drinks': [
        {'en': 'Tea', 'ml': 'ചായ', 'category': 'Hot Drinks', 'unit': 'cup'},
        {'en': 'Coffee', 'ml': 'കാപ്പി', 'category': 'Hot Drinks', 'unit': 'cup'},
        {'en': 'Black Tea', 'ml': 'കട്ടൻ ചായ', 'category': 'Hot Drinks', 'unit': 'cup'},
        {'en': 'Sulaimani', 'ml': 'സുലൈമാനി', 'category': 'Hot Drinks', 'unit': 'cup'},
        {'en': 'Milk', 'ml': 'പാൽ', 'category': 'Hot Drinks', 'unit': 'cup'},
      ],
      'Snacks': [
        {'en': 'Puffs', 'ml': 'പഫ്‌സ്', 'category': 'Snacks', 'unit': 'pcs'},
        {'en': 'Egg Puffs', 'ml': 'എഗ് പഫ്‌സ്', 'category': 'Snacks', 'unit': 'pcs'},
        {'en': 'Veg Puffs', 'ml': 'വെജ് പഫ്‌സ്', 'category': 'Snacks', 'unit': 'pcs'},
        {'en': 'Pazhampori', 'ml': 'പഴംപൊരി', 'category': 'Snacks', 'unit': 'pcs'},
        {'en': 'Parippuvada', 'ml': 'പരിപ്പുവട', 'category': 'Snacks', 'unit': 'pcs'},
        {'en': 'Uzhunnuvada', 'ml': 'ഉഴുന്നുവട', 'category': 'Snacks', 'unit': 'pcs'},
        {'en': 'Biscuit', 'ml': 'ബിസ്കറ്റ്', 'category': 'Snacks', 'unit': 'pcs'},
      ],
      'Cold Drinks': [
        {'en': 'Water Bottle', 'ml': 'വെള്ളം ബോട്ടിൽ', 'category': 'Cold Drinks', 'unit': 'pcs'},
        {'en': 'Soft Drink', 'ml': 'ശീതളപാനീയം', 'category': 'Cold Drinks', 'unit': 'pcs'},
      ],
    };

    final preset = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Common items / സാധാരണ ഉൽപ്പന്നങ്ങൾ'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: groups.entries.expand((group) => [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(group.key, style: Theme.of(dialogContext).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                ),
                ...group.value.map((item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.add_circle_outline),
                  title: Text(item['en']!),
                  subtitle: Text(item['ml']!),
                  onTap: () => Navigator.pop(dialogContext, item),
                )),
              ]).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
        ],
      ),
    );
    if (preset == null || !mounted) return;

    final exists = _products.any((product) =>
        (product['name_en'] ?? '').toString().trim().toLowerCase() ==
        preset['en']!.toLowerCase());
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${preset['en']} is already in your products.')),
      );
      return;
    }
    // Ensure the preset's category exists before opening the product form.
    // Common-item presets should create their standard category automatically.
    final categoryName = preset['category']!;
    final categoryMl = switch (categoryName) {
      'Hot Drinks' => 'ചൂടുപാനീയങ്ങൾ',
      'Snacks' => 'പലഹാരങ്ങൾ',
      'Cold Drinks' => 'തണുത്ത പാനീയങ്ങൾ',
      _ => categoryName,
    };
    final categoryExists = _categories.any(
      (category) => (category['name_en'] ?? '')
          .toString()
          .trim()
          .toLowerCase() == categoryName.toLowerCase(),
    );
    if (!categoryExists) {
      try {
        await SupabaseService.client.from('categories').insert({
          'name_en': categoryName,
          'name_ml': categoryMl,
        });
        await _loadData();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create category: ${_friendlyError(error)}')),
        );
        return;
      }
    }
    await _openProductForm(preset: preset);
  }

  Future<void> _addCategory() async {
    final enController = TextEditingController();
    final mlController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add category / വിഭാഗം ചേർക്കുക'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: enController,
                decoration: const InputDecoration(
                  labelText: 'Category name (English)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Enter a category name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: mlController,
                decoration: const InputDecoration(
                  labelText: 'Category name (Malayalam)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        await SupabaseService.client.from('categories').insert({
          'name_en': enController.text.trim(),
          'name_ml': mlController.text.trim(),
        });
        await _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Category added.')),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not add category. Please try again.')),
          );
        }
      }
    }
    enController.dispose();
    mlController.dispose();
  }

  Future<bool> _deleteCategory(Map<String, dynamic> category) async {
    final name = (category['name_en'] ?? 'this category').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete category?'),
        content: Text(
          'Delete "$name"? Categories linked to products cannot be deleted. Reassign those products first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;

    try {
      final linkedProducts = await SupabaseService.client
          .from('products')
          .select('id')
          .eq('category_id', category['id'])
          .limit(1);
      if (linkedProducts.isNotEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '"$name" is used by products. Change those products to another category before deleting it.',
              ),
            ),
          );
        }
        return false;
      }

      await SupabaseService.client
          .from('categories')
          .delete()
          .eq('id', category['id']);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"$name" category deleted.')),
        );
      }
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not delete category. Check admin permission and try again.',
            ),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _manageCategories() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Manage categories / വിഭാഗങ്ങൾ നിയന്ത്രിക്കുക'),
          content: SizedBox(
            width: 420,
            child: _categories.isEmpty
                ? const Text('No categories available.')
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final category = _categories[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text((category['name_en'] ?? '').toString()),
                        subtitle: Text((category['name_ml'] ?? '').toString()),
                        trailing: IconButton(
                          tooltip: 'Delete category',
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () async {
                            final deleted = await _deleteCategory(category);
                            if (deleted) setDialogState(() {});
                          },
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final name = (product['name_en'] ?? 'this product').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text(
          'Are you sure you want to delete "$name"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await SupabaseService.client
          .from('products')
          .delete()
          .eq('id', product['id']);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$name" deleted.')),
      );
      await _loadData();
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().toLowerCase();
      final linked = message.contains('foreign key') ||
          message.contains('violates') ||
          message.contains('constraint');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            linked
                ? 'This product is linked to existing records, so it cannot be deleted.'
                : 'Could not delete product. Check admin permission and try again.',
          ),
        ),
      );
    }
  }

  Future<void> _toggleAvailability(Map<String, dynamic> product) async {
    final nextValue = product['is_available'] != true;
    try {
      await SupabaseService.client
          .from('products')
          .update({
            'is_available': nextValue,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', product['id']);
      await _loadData();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update product availability.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _products.where((p) => p['is_available'] == true).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products / ഉൽപ്പന്നങ്ങൾ'),
        actions: [
          IconButton(
            tooltip: 'Common items',
            onPressed: _openCommonItems,
            icon: const Icon(Icons.flash_on_outlined),
          ),
          IconButton(
            tooltip: 'Add category',
            onPressed: _addCategory,
            icon: const Icon(Icons.category_outlined),
          ),
          IconButton(
            tooltip: 'Manage categories',
            onPressed: _manageCategories,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProductForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add product'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _CountCard(
                          label: 'Total products',
                          count: _products.length,
                          icon: Icons.inventory_2_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _CountCard(
                          label: 'Available',
                          count: activeCount,
                          icon: Icons.check_circle_outline,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (value) => setState(() => _search = value),
                    decoration: InputDecoration(
                      hintText: 'Search products / തിരയുക',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () => setState(() => _search = ''),
                              icon: const Icon(Icons.close),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildProductList()),
          ],
        ),
      ),
    );
  }

  Widget _buildProductList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 42),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    final products = _filteredProducts;
    if (products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.inventory_2_outlined, size: 52, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                _search.isEmpty ? 'No products yet' : 'No matching products',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                _search.isEmpty
                    ? 'Add your first tea shop product.'
                    : 'Try another product name or SKU.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        itemCount: products.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final product = products[index];
          final available = product['is_available'] == true;
          final category = _categories.where(
            (item) => item['id'] == product['category_id'],
          );
          final categoryName = category.isEmpty
              ? 'Uncategorized'
              : (category.first['name_en'] ?? 'Uncategorized').toString();
          final nameMl = (product['name_ml'] ?? '').toString();
          final sku = (product['sku'] ?? '').toString();
          final price = (product['price'] as num?)?.toDouble() ?? 0;
          final stock = (product['stock_qty'] as num?)?.toDouble() ?? 0;
          final unit = (product['unit'] ?? 'pcs').toString();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(
                      Icons.local_cafe_outlined,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (product['name_en'] ?? '').toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                        if (nameMl.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(nameMl, style: Theme.of(context).textTheme.bodySmall),
                        ],
                        const SizedBox(height: 5),
                        Text(
                          '$categoryName · Stock: $stock $unit${sku.isEmpty ? '' : ' · SKU: $sku'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Text(
                              '₹${price.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: available ? Colors.green.shade50 : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                available ? 'Available' : 'Unavailable',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: available ? Colors.green.shade800 : Colors.grey.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') _openProductForm(product: product);
                      if (value == 'toggle') _toggleAvailability(product);
                      if (value == 'delete') _deleteProduct(product);
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.edit_outlined),
                          title: Text('Edit'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'toggle',
                        child: ListTile(
                          dense: true,
                          leading: Icon(available ? Icons.visibility_off : Icons.visibility),
                          title: Text(available ? 'Mark unavailable' : 'Mark available'),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          dense: true,
                          leading: Icon(Icons.delete_outline, color: Colors.red),
                          title: Text('Delete product'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.label,
    required this.count,
    required this.icon,
  });

  final String label;
  final int count;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    '$count',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({
    required this.product,
    required this.categories,
    this.preset,
  });

  final Map<String, dynamic>? product;
  final List<Map<String, dynamic>> categories;
  final Map<String, String>? preset;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameEn;
  late final TextEditingController _nameMl;
  late final TextEditingController _sku;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late String _unit;
  String? _categoryId;

  static const _units = ['pcs', 'cup', 'plate', 'kg', 'g', 'ltr', 'ml'];

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameEn = TextEditingController(text: product?['name_en']?.toString() ?? widget.preset?['en'] ?? '');
    _nameMl = TextEditingController(text: product?['name_ml']?.toString() ?? widget.preset?['ml'] ?? '');
    _sku = TextEditingController(text: product?['sku']?.toString() ?? '');
    _price = TextEditingController(text: product?['price']?.toString() ?? '');
    _stock = TextEditingController(text: product?['stock_qty']?.toString() ?? '0');
    _unit = _units.contains(product?['unit']) ? product!['unit'] as String : (widget.preset?['unit'] ?? 'pcs');
    _categoryId = product?['category_id']?.toString();
    if (_categoryId == null && widget.preset != null) {
      final categoryName = widget.preset!['category']!.toLowerCase();
      for (final category in widget.categories) {
        if ((category['name_en'] ?? '').toString().toLowerCase() == categoryName) {
          _categoryId = category['id'].toString();
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _nameEn.dispose();
    _nameMl.dispose();
    _sku.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  String? _validateNumber(String? value, {required bool allowZero}) {
    final number = double.tryParse((value ?? '').trim());
    if (number == null || !number.isFinite || number < 0 || (!allowZero && number == 0)) {
      return allowZero ? 'Enter a valid number' : 'Price must be greater than 0';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'name_en': _nameEn.text.trim(),
      'name_ml': _nameMl.text.trim(),
      'sku': _sku.text.trim().isEmpty ? null : _sku.text.trim(),
      'price': double.parse(_price.text.trim()),
      'stock_qty': double.parse(_stock.text.trim()),
      'unit': _unit,
      'category_id': _categoryId,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product == null ? 'Add product' : 'Edit product'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameEn,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Product name (English) *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? 'Enter product name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameMl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Product name (Malayalam)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _sku,
                  decoration: const InputDecoration(
                    labelText: 'SKU / Code (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: _categoryId,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No category'),
                    ),
                    ...widget.categories.map(
                      (category) => DropdownMenuItem<String?>(
                        value: category['id'].toString(),
                        child: Text(category['name_en'].toString()),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Selling price (₹) *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _validateNumber(value, allowZero: false),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _stock,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Stock quantity',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => _validateNumber(value, allowZero: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _unit,
                        decoration: const InputDecoration(
                          labelText: 'Unit',
                          border: OutlineInputBorder(),
                        ),
                        items: _units
                            .map((unit) => DropdownMenuItem(value: unit, child: Text(unit)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => _unit = value);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Save product'),
        ),
      ],
    );
  }
}
