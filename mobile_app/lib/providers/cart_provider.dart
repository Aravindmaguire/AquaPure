import 'package:flutter/foundation.dart';

import '../models/cart_item_model.dart';
import '../models/product_model.dart';
import '../models/user_model.dart';

/// Manages shopping cart items, dealer bulk quantities, and automatic INR totals.
class CartProvider extends ChangeNotifier {
  final Map<String, CartItem> _items = {};

  List<CartItem> get items => List.unmodifiable(_items.values);
  bool get isEmpty => _items.isEmpty;
  int get distinctItemCount => _items.length;

  int get totalUnitCount =>
      _items.values.fold(0, (sum, item) => sum + item.quantity);

  int quantityOf(String productId) => _items[productId]?.quantity ?? 0;

  bool contains(String productId) => _items.containsKey(productId);

  void addToCart(Product product, {int quantity = 1}) {
    if (quantity <= 0 || !product.inStock) return;
    final existing = _items[product.id];
    final nextQty = ((existing?.quantity ?? 0) + quantity).clamp(
      1,
      product.stockQuantity,
    );
    _items[product.id] = CartItem(product: product, quantity: nextQty);
    notifyListeners();
  }

  void removeFromCart(String productId) {
    if (_items.remove(productId) != null) {
      notifyListeners();
    }
  }

  void incrementQuantity(String productId, {int step = 1}) {
    final existing = _items[productId];
    if (existing == null || step <= 0) return;
    final nextQty = (existing.quantity + step).clamp(
      1,
      existing.product.stockQuantity,
    );
    if (nextQty != existing.quantity) {
      _items[productId] = existing.copyWith(quantity: nextQty);
      notifyListeners();
    }
  }

  void decrementQuantity(String productId, {int step = 1}) {
    final existing = _items[productId];
    if (existing == null || step <= 0) return;
    final nextQty = existing.quantity - step;
    if (nextQty <= 0) {
      _items.remove(productId);
    } else {
      _items[productId] = existing.copyWith(quantity: nextQty);
    }
    notifyListeners();
  }

  void setQuantity(String productId, int quantity) {
    final existing = _items[productId];
    if (existing == null) return;
    if (quantity <= 0) {
      _items.remove(productId);
    } else {
      final clamped = quantity.clamp(1, existing.product.stockQuantity);
      _items[productId] = existing.copyWith(quantity: clamped);
    }
    notifyListeners();
  }

  double subtotalInr(UserRole role) {
    return _items.values.fold(0.0, (sum, item) => sum + item.lineTotal(role));
  }

  double retailSubtotalInr() {
    return _items.values.fold(0.0, (sum, item) => sum + item.retailLineTotal());
  }

  double dealerSavingsInr(UserRole role) {
    if (role != UserRole.dealer) return 0;
    return (retailSubtotalInr() - subtotalInr(role)).clamp(0, double.infinity);
  }

  double shippingFeeInr(UserRole role) {
    if (_items.isEmpty) return 0;
    final subtotal = subtotalInr(role);
    final freeThreshold = role == UserRole.dealer ? 15000.0 : 2500.0;
    return subtotal >= freeThreshold ? 0.0 : 149.0;
  }

  double gstInr(UserRole role) {
    return (subtotalInr(role) * 0.18).roundToDouble();
  }

  double grandTotalInr(UserRole role) {
    return subtotalInr(role) + shippingFeeInr(role) + gstInr(role);
  }

  void clear() {
    if (_items.isNotEmpty) {
      _items.clear();
      notifyListeners();
    }
  }
}
