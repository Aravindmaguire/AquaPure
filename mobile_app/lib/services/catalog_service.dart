import '../models/product_model.dart';

/// Firebase-ready catalog contract.

abstract class CatalogService {
  Future<List<Product>> fetchProducts();
}
