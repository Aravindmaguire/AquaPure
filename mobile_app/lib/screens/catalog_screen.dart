import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/product_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/category_chip_bar.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/product_card.dart';
import '../widgets/status_badge.dart';
import 'product_details_screen.dart';

/// Full 52-item product catalog with search, category filter chips, and sort options.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.onOpenCart});

  final VoidCallback onOpenCart;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<CatalogProvider>().searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();
    final cart = context.watch<CartProvider>();

    final role = auth.currentRole;
    final isDealer = auth.isDealer;
    final products = catalog.filteredProducts(role);

    final categoryCounts = {
      for (final c in ProductCategory.values) c: catalog.countForCategory(c),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Catalog'),
        actions: [
          PopupMenuButton<CatalogSort>(
            tooltip: 'Sort products',
            initialValue: catalog.sortOption,
            onSelected: catalog.setSortOption,
            icon: const Icon(Icons.sort_rounded),
            itemBuilder: (context) => CatalogSort.values
                .map(
                  (sort) => PopupMenuItem(
                    value: sort,
                    child: Row(
                      children: [
                        if (catalog.sortOption == sort)
                          Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: theme.colorScheme.primary,
                          )
                        else
                          const SizedBox(width: 18),
                        const SizedBox(width: 8),
                        Text(sort.label),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchController,
              onChanged: catalog.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Search RO purifiers, pumps, membranes, SKU...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: catalog.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          catalog.setSearchQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),

          // Category Chips
          CategoryChipBar(
            selectedCategory: catalog.selectedCategory,
            onSelect: catalog.selectCategory,
            totalCount: catalog.allProducts.length,
            categoryCounts: categoryCounts,
          ),

          // Role Pricing Strip + Result Count
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${products.length} products',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: StatusBadge(
                    compact: true,
                    label: isDealer ? 'Dealer Wholesale' : 'Customer Retail',
                    icon: isDealer
                        ? Icons.local_offer_outlined
                        : Icons.person_outline_rounded,
                    color: isDealer
                        ? AppColors.aqua
                        : theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),

          // Product Grid
          Expanded(
            child: products.isEmpty
                ? EmptyStateView(
                    icon: Icons.search_off_rounded,
                    title: catalog.allProducts.isEmpty
                        ? 'Catalog unavailable'
                        : 'No matching products',
                    subtitle: catalog.allProducts.isEmpty
                        ? 'No products loaded. Try again shortly.'
                        : 'Try a different search keyword or reset category filters.',
                    actionLabel: catalog.allProducts.isEmpty
                        ? 'Retry'
                        : 'Reset Filters',
                    onAction: () {
                      _searchController.clear();
                      catalog.clearFilters();
                      if (catalog.allProducts.isEmpty) catalog.refreshCatalog();
                    },
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.56,
                        ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      final qty = cart.quantityOf(product.id);
                      return ProductCard(
                        product: product,
                        role: role,
                        cartQuantity: qty,
                        heroTagPrefix: 'catalog',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ProductDetailsScreen(
                                productId: product.id,
                                heroTagPrefix: 'catalog',
                                onGoToCart: widget.onOpenCart,
                              ),
                            ),
                          );
                        },
                        onAddToCart: () {
                          final addQty = role == UserRole.dealer
                              ? product.dealerMoq
                              : 1;
                          cart.addToCart(product, quantity: addQty);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Added $addQty × ${product.name} to cart',
                                ),
                                duration: const Duration(seconds: 2),
                                action: SnackBarAction(
                                  label: 'VIEW CART',
                                  onPressed: widget.onOpenCart,
                                ),
                              ),
                            );
                        },
                        onIncrement: () => cart.incrementQuantity(product.id),
                        onDecrement: () => cart.decrementQuantity(product.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
