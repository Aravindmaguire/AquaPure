import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/quantity_stepper.dart';
import '../widgets/status_badge.dart';

/// Detailed product view with Customer vs Dealer pricing and bulk quantity selector.
class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({
    super.key,
    required this.productId,
    this.heroTagPrefix = 'catalog',
    this.onGoToCart,
  });

  final String productId;
  final String heroTagPrefix;
  final VoidCallback? onGoToCart;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late int _selectedQty;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final product = context.read<CatalogProvider>().findById(
        widget.productId,
      );
      final isDealer = context.read<AuthProvider>().isDealer;
      if (product != null) {
        _selectedQty = isDealer
            ? product.dealerMoq.clamp(1, product.stockQuantity)
            : 1;
      } else {
        _selectedQty = 1;
      }
      _initialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();
    final cart = context.watch<CartProvider>();

    final product = catalog.findById(widget.productId);
    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Product Details')),
        body: const Center(child: Text('Product not found')),
      );
    }

    final role = auth.currentRole;
    final isDealer = role == UserRole.dealer;
    final unitPrice = product.priceForRole(role);
    final inCartQty = cart.quantityOf(product.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(product.category.shortLabel),
        actions: [
          if (widget.onGoToCart != null)
            IconButton(
              tooltip: 'Open Cart',
              onPressed: () {
                Navigator.of(context).pop();
                widget.onGoToCart!();
              },
              icon: Badge(
                isLabelVisible: cart.totalUnitCount > 0,
                label: Text('${cart.totalUnitCount}'),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image Stage
            Container(
              width: double.infinity,
              height: 290,
              color: const Color(0xFFEDF1F5),
              padding: const EdgeInsets.all(20),
              child: Hero(
                tag: '${widget.heroTagPrefix}-img-${product.id}',
                child: Image.asset(product.imagePath, fit: BoxFit.contain),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusBadge(
                        compact: true,
                        label: product.category.label,
                        icon: product.category.icon,
                        color: theme.colorScheme.secondary,
                      ),

                      StatusBadge(
                        compact: true,
                        label: product.inStock
                            ? 'In Stock (${product.stockQuantity})'
                            : 'Out of Stock',
                        color: product.inStock
                            ? AppColors.success
                            : AppColors.error,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF59E0B),
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${product.rating.toStringAsFixed(1)} (${product.reviewCount})',
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(product.name, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Text(
                    'SKU: ${product.sku}  •  ${product.specBadge}  •  ${product.warrantyMonths}M Warranty',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),

                  // Role-Aware Pricing Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isDealer
                                        ? 'Dealer Wholesale Price'
                                        : 'Customer Retail Price (MRP)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.secondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        AppFormatters.formatInr(unitPrice),
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '/ unit',
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (isDealer)
                                StatusBadge(
                                  label:
                                      'Save ${product.dealerDiscountPercent}%',
                                  color: AppColors.success,
                                ),
                            ],
                          ),
                          const Divider(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isDealer
                                      ? 'Retail MRP: ${AppFormatters.formatInr(product.retailPriceInr)} • Recommended MOQ: ${product.dealerMoq} units'
                                      : 'Wholesale pricing is available to approved dealers.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Quantity & Dealer Bulk Selector
                  Text(
                    isDealer ? 'Bulk Order Quantity' : 'Select Quantity',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      QuantityStepper(
                        quantity: _selectedQty,
                        maxQuantity: product.stockQuantity,
                        onDecrement: () {
                          if (_selectedQty > 1) {
                            setState(() => _selectedQty--);
                          }
                        },
                        onIncrement: () {
                          if (_selectedQty < product.stockQuantity) {
                            setState(() => _selectedQty++);
                          }
                        },
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Line Total: ${AppFormatters.formatInr(unitPrice * _selectedQty)}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isDealer) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preset in {
                          product.dealerMoq,
                          5,
                          10,
                          25,
                        }.where((q) => q <= product.stockQuantity))
                          ActionChip(
                            label: Text('$preset units'),
                            onPressed: () {
                              setState(() => _selectedQty = preset);
                            },
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 22),
                  Text('Overview', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(product.description, style: theme.textTheme.bodyLarge),

                  if (product.highlights.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Key Engineering Highlights',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    ...product.highlights.map(
                      (point) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 3),
                              child: Icon(
                                Icons.check_circle_rounded,
                                size: 17,
                                color: AppColors.aqua,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                point,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.dividerColor)),
          ),
          child: Row(
            children: [
              if (inCartQty > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'In Cart',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '$inCartQty units',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: product.inStock
                      ? () {
                          cart.addToCart(product, quantity: _selectedQty);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Added $_selectedQty × ${product.name} to cart',
                                ),
                                action: widget.onGoToCart != null
                                    ? SnackBarAction(
                                        label: 'VIEW CART',
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                          widget.onGoToCart!();
                                        },
                                      )
                                    : null,
                              ),
                            );
                        }
                      : null,
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text(
                    product.inStock
                        ? 'Add $_selectedQty to Cart • ${AppFormatters.formatInr(unitPrice * _selectedQty)}'
                        : 'Currently Out of Stock',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
