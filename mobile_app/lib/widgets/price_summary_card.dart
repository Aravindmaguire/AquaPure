import 'package:material_ui/material_ui.dart';

import '../models/user_model.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';

/// Displays transparent subtotal, dealer wholesale savings, delivery, GST, and total.
class PriceSummaryCard extends StatelessWidget {
  const PriceSummaryCard({
    super.key,
    required this.role,
    required this.subtotalInr,
    required this.dealerSavingsInr,
    required this.shippingInr,
    required this.gstInr,
    required this.grandTotalInr,
  });

  final UserRole role;
  final double subtotalInr;
  final double dealerSavingsInr;
  final double shippingInr;
  final double gstInr;
  final double grandTotalInr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDealer = role == UserRole.dealer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Price Summary',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isDealer ? 'Wholesale Tier' : 'Retail Tier',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _PriceRow(
              label: isDealer ? 'Wholesale Subtotal' : 'Item Subtotal',
              value: AppFormatters.formatInr(subtotalInr),
            ),
            if (isDealer && dealerSavingsInr > 0) ...[
              const SizedBox(height: 8),
              _PriceRow(
                label: 'Dealer Savings vs MRP',
                value: '-${AppFormatters.formatInr(dealerSavingsInr)}',
                valueColor: AppColors.success,
              ),
            ],
            const SizedBox(height: 8),
            _PriceRow(
              label: 'Delivery Charges',
              value: shippingInr == 0
                  ? 'FREE'
                  : AppFormatters.formatInr(shippingInr),
              valueColor: shippingInr == 0 ? AppColors.success : null,
            ),
            const SizedBox(height: 8),
            _PriceRow(
              label: 'Estimated GST (18%)',
              value: AppFormatters.formatInr(gstInr),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Grand Total',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  AppFormatters.formatInr(grandTotalInr),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(fontWeight: FontWeight.w600, color: valueColor),
        ),
      ],
    );
  }
}
