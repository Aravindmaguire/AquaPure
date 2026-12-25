import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/order_model.dart';
import '../models/user_model.dart';

import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/order_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/status_badge.dart';

/// Displays simulated order history with itemized breakdowns and quick reorder.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  Color _statusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.requested:
      case OrderStatus.confirmed:
        return AppColors.aqua;
      case OrderStatus.processing:
        return AppColors.warning;
      case OrderStatus.dispatched:
        return AppColors.oceanBlue;
      case OrderStatus.delivered:
        return AppColors.success;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final orders = context.watch<OrderProvider>().orders;
    final catalog = context.read<CatalogProvider>();
    final cart = context.read<CartProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Order History')),
      body: orders.isEmpty
          ? const EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              subtitle: 'Your orders will appear here after checkout.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = orders[index];
                final isDealerOrder = order.roleAtOrder == UserRole.dealer;

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    order.id,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppFormatters.formatDateTime(
                                      order.createdAt,
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              compact: true,
                              label: order.status.label,
                              color: _statusColor(order.status),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            StatusBadge(
                              compact: true,
                              label: isDealerOrder
                                  ? 'Dealer Wholesale'
                                  : 'Customer Retail',
                              color: isDealerOrder
                                  ? AppColors.aqua
                                  : theme.colorScheme.primary,
                            ),
                            if (order.isSimulated)
                              const StatusBadge(
                                compact: true,
                                label: 'Simulated Order',
                                color: AppColors.lightTextSecondary,
                              )
                            else
                              const StatusBadge(
                                compact: true,
                                label: 'Test payment verified',
                                color: AppColors.success,
                              ),
                          ],
                        ),
                        const Divider(height: 20),
                        ...order.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDF1F5),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.asset(
                                      item.imagePath,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.productName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        '${item.quantity} × ${AppFormatters.formatInr(item.unitPriceInr)}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatInr(item.lineTotalInr),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Order total (${order.paymentMethod})',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  Text(
                                    AppFormatters.formatInr(order.totalInr),
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: theme.colorScheme.primary,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                var added = 0;
                                for (final line in order.items) {
                                  final product = catalog.findById(
                                    line.productId,
                                  );
                                  if (product != null && product.inStock) {
                                    cart.addToCart(
                                      product,
                                      quantity: line.quantity,
                                    );
                                    added++;
                                  }
                                }
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Added $added item(s) from ${order.id} to cart',
                                      ),
                                    ),
                                  );
                              },
                              icon: const Icon(Icons.replay_rounded, size: 17),
                              label: const Text('Reorder'),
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
