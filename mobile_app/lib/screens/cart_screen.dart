import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/price_summary_card.dart';
import '../widgets/quantity_stepper.dart';
import '../widgets/status_badge.dart';
import 'checkout_screen.dart';

/// Shopping cart supporting quantity adjustments, dealer bulk presets, and live INR totals.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key, required this.onBrowseCatalog});

  final VoidCallback onBrowseCatalog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final role = auth.currentRole;
    final isDealer = role == UserRole.dealer;

    final subtotal = cart.subtotalInr(role);
    final savings = cart.dealerSavingsInr(role);
    final shipping = cart.shippingFeeInr(role);
    final gst = cart.gstInr(role);
    final grandTotal = cart.grandTotalInr(role);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          cart.isEmpty
              ? 'Shopping Cart'
              : 'Cart (${cart.totalUnitCount} units)',
        ),
        actions: [
          if (!cart.isEmpty)
            TextButton(onPressed: cart.clear, child: const Text('Clear')),
        ],
      ),
      body: cart.isEmpty
          ? EmptyStateView(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              subtitle: 'Explore water purifiers, dispensers, booster pumps, membranes, and spare parts.',
              actionLabel: 'Browse Catalog',
              onAction: onBrowseCatalog,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                if (cart.distinctItemCount > 8)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Split your cart into orders of up to 8 different products. Bulk quantities are supported.',
                    ),
                  ),
                if (isDealer) ...[
                  StatusBadge(
                    label:
                        'Dealer Bulk Pricing Active • Saving ${AppFormatters.formatInr(savings)} vs MRP',
                    icon: Icons.storefront_rounded,
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 12),
                ],
                ...cart.items.map((item) {
                  final product = item.product;
                  final unitPrice = item.unitPrice(role);
                  final lineTotal = item.lineTotal(role);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 78,
                                  height: 78,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDF1F5),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.asset(
                                      product.imagePath,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              product.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'Remove item',
                                            onPressed: () =>
                                                cart.removeFromCart(product.id),
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        '${AppFormatters.formatInr(unitPrice)} / unit  •  SKU ${product.sku}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          QuantityStepper(
                                            compact: true,
                                            quantity: item.quantity,
                                            maxQuantity: product.stockQuantity,
                                            onDecrement: () => cart
                                                .decrementQuantity(product.id),
                                            onIncrement: () => cart
                                                .incrementQuantity(product.id),
                                          ),
                                          const Spacer(),
                                          Text(
                                            AppFormatters.formatInr(lineTotal),
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      theme.colorScheme.primary,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (isDealer) ...[
                              const Divider(height: 18),
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Bulk:',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(width: 6),
                                        for (final step in [5, 10])
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: 6,
                                            ),
                                            child: ActionChip(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              label: Text('+$step'),
                                              onPressed:
                                                  item.quantity <
                                                      product.stockQuantity
                                                  ? () =>
                                                        cart.incrementQuantity(
                                                          product.id,
                                                          step: step,
                                                        )
                                                  : null,
                                            ),
                                          ),
                                      ],
                                    ),
                                    Text(
                                      item.meetsDealerMoq(role)
                                          ? 'MOQ ${product.dealerMoq} met'
                                          : 'MOQ ${product.dealerMoq}+',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: item.meetsDealerMoq(role)
                                            ? AppColors.success
                                            : AppColors.warning,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 6),
                PriceSummaryCard(
                  role: role,
                  subtotalInr: subtotal,
                  dealerSavingsInr: savings,
                  shippingInr: shipping,
                  gstInr: gst,
                  grandTotalInr: grandTotal,
                ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: theme.dividerColor)),
                ),
                child: Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total (incl. GST)',
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          AppFormatters.formatInr(grandTotal),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: cart.distinctItemCount > 8
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const CheckoutScreen(),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.lock_outline_rounded, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Proceed to Checkout', maxLines: 1),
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
