import 'package:flutter/foundation.dart';

import '../services/firestore_store.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';
import '../models/user_model.dart';
import '../services/catalog_service.dart';

enum CatalogSort {
  featured('Featured'),
  priceLowToHigh('Price: Low to High'),
  priceHighToLow('Price: High to Low'),
  topRated('Top Rated');

  const CatalogSort(this.label);
  final String label;
}

/// Manages product catalog, search, category filtering, sorting, and stock updates.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider({
    required this.catalogService,
    List<Product> initial = const [],
  }) : _products = List.of(initial);
  bool get cloud => catalogService is FirestoreCatalog;
  bool loading = false;
  bool failed = false;
  int _version = 0;
  void clearSession() {
    _version++;
    loading = false;
    failed = false;
    if (cloud) _products = [];
    clearFilters();
  }

  Future<void> activate(bool dealer) async {
    final service = catalogService;
    if (service is! FirestoreCatalog) return;
    service.dealer = dealer;
    _products = [];
    await refreshCatalog();
  }

  final CatalogService catalogService;
  List<Product> _products;
  ProductCategory? _selectedCategory;
  String _searchQuery = '';
  CatalogSort _sortOption = CatalogSort.featured;

  List<Product> get allProducts => List.unmodifiable(_products);
  ProductCategory? get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  CatalogSort get sortOption => _sortOption;

  Future<void> refreshCatalog() async {
    final version = ++_version;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final items = await catalogService.fetchProducts();
      if (version == _version) _products = items;
    } catch (_) {
      if (version == _version) failed = true;
    } finally {
      if (version == _version) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void selectCategory(ProductCategory? category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    if (_searchQuery != query) {
      _searchQuery = query;
      notifyListeners();
    }
  }

  void clearFilters() {
    _selectedCategory = null;
    _searchQuery = '';
    _sortOption = CatalogSort.featured;
    notifyListeners();
  }

  void setSortOption(CatalogSort sort) {
    if (_sortOption != sort) {
      _sortOption = sort;
      notifyListeners();
    }
  }

  int countForCategory(ProductCategory category) {
    return _products.where((p) => p.category == category).length;
  }

  List<Product> get featuredProducts {
    return [
      for (final index in [0, 1, 3, 12, 22, 36])
        if (index < _products.length) _products[index],
    ];
  }

  List<Product> filteredProducts(UserRole role) {
    final query = _searchQuery.trim().toLowerCase();

    final filtered = _products.where((product) {
      if (_selectedCategory != null && product.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      return product.name.toLowerCase().contains(query) ||
          product.sku.toLowerCase().contains(query) ||
          product.specBadge.toLowerCase().contains(query) ||
          product.category.label.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query);
    }).toList();

    switch (_sortOption) {
      case CatalogSort.featured:
        break;
      case CatalogSort.priceLowToHigh:
        filtered.sort(
          (a, b) => a.priceForRole(role).compareTo(b.priceForRole(role)),
        );
      case CatalogSort.priceHighToLow:
        filtered.sort(
          (a, b) => b.priceForRole(role).compareTo(a.priceForRole(role)),
        );
      case CatalogSort.topRated:
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return filtered;
  }

  Product? findById(String id) {
    for (final product in _products) {
      if (product.id == id) return product;
    }
    return null;
  }

  void decrementStockForOrder(List<OrderLineItem> orderedItems) {
    final updated = List<Product>.from(_products);
    for (final line in orderedItems) {
      final index = updated.indexWhere((p) => p.id == line.productId);
      if (index != -1) {
        final current = updated[index];
        final nextStock = (current.stockQuantity - line.quantity).clamp(
          0,
          current.stockQuantity,
        );
        updated[index] = current.copyWith(stockQuantity: nextStock);
      }
    }
    _products = updated;
    notifyListeners();
  }
}
