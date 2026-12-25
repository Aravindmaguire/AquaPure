import 'product_model.dart';
import 'user_model.dart';

/// Represents a product line item inside the shopping cart.
class CartItem {
  const CartItem({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  num unitPrice(UserRole role) => product.priceForRole(role);

  double lineTotal(UserRole role) => unitPrice(role).toDouble() * quantity;

  double retailLineTotal() => product.retailPriceInr.toDouble() * quantity;

  double dealerSavings(UserRole role) {
    if (role != UserRole.dealer) return 0;
    return (retailLineTotal() - lineTotal(role)).clamp(0, double.infinity);
  }

  bool meetsDealerMoq(UserRole role) {
    if (role != UserRole.dealer) return true;
    return quantity >= product.dealerMoq;
  }

  CartItem copyWith({Product? product, int? quantity}) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }
}
