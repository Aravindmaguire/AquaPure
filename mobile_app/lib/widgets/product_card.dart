import 'package:material_ui/material_ui.dart';

import '../models/product_model.dart';
import '../models/user_model.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'quantity_stepper.dart';

/// Professional e-commerce product card supporting Customer retail & Dealer wholesale views.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.role,
    required this.cartQuantity,
    required this.onTap,
    required this.onAddToCart,
    required this.onIncrement,
    required this.onDecrement,
    this.heroTagPrefix = 'catalog',
  });

  final Product product;
  final UserRole role;
  final int cartQuantity;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final String heroTagPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDealer = role == UserRole.dealer;
    final activePrice = product.priceForRole(role);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image Frame
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1.26,
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFFEDF1F5),
                    child: Hero(
                      tag: '$heroTagPrefix-img-${product.id}',
                      child: Image.asset(
                        product.imagePath,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Icon(
                            product.category.icon,
                            size: 42,
                            color: AppColors.deepBlue,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isDealer
                          ? AppColors.deepBlue
                          : Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDealer
                            ? AppColors.aqua.withValues(alpha: 0.4)
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: Text(
                      isDealer
                          ? '${product.dealerDiscountPercent}% DEALER OFF'
                          : product.specBadge,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isDealer
                            ? AppColors.aquaBright
                            : AppColors.deepBlue,
                      ),
                    ),
                  ),
                ),
                if (product.stockQuantity <= 10)
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: product.inStock
                            ? AppColors.warningSoft
                            : AppColors.errorSoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        product.inStock
                            ? 'Only ${product.stockQuantity} left'
                            : 'Out of stock',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: product.inStock
                              ? AppColors.warning
                              : AppColors.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Details & Pricing
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.category.shortLabel.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: theme.colorScheme.secondary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: Color(0xFFF59E0B),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          product.rating.toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const Spacer(),
                    if (isDealer) ...[
                      Text(
                        'MRP ${AppFormatters.formatInr(product.retailPriceInr)} • MOQ ${product.dealerMoq}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      const SizedBox(height: 1),
                    ],
                    Text(
                      AppFormatters.formatInr(activePrice),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (cartQuantity > 0)
                      Center(
                        child: QuantityStepper(
                          compact: true,
                          quantity: cartQuantity,
                          maxQuantity: product.stockQuantity,
                          onDecrement: onDecrement,
                          onIncrement: onIncrement,
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 34,
                        child: ElevatedButton(
                          onPressed: product.inStock ? onAddToCart : null,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: Text(
                            isDealer
                                ? 'Add Bulk (${product.dealerMoq})'
                                : 'Add to Cart',
                          ),
                        ),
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
