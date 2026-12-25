import 'package:material_ui/material_ui.dart';

import 'user_model.dart';

/// Five core AquaPure product categories.
enum ProductCategory {
  waterPurifiers(
    label: 'Water Purifiers',
    shortLabel: 'Purifiers',
    subtitle: 'RO, UV, UF & Alkaline systems',
    icon: Icons.water_drop_rounded,
  ),
  waterDispensers(
    label: 'Water Dispensers',
    shortLabel: 'Dispensers',
    subtitle: 'Hot, cold & commercial coolers',
    icon: Icons.local_drink_rounded,
  ),
  waterPumps(
    label: 'Water Pumps',
    shortLabel: 'Pumps',
    subtitle: 'Booster, pressure & multistage',
    icon: Icons.speed_rounded,
  ),
  filters(
    label: 'Filters',
    shortLabel: 'Filters',
    subtitle: 'Membranes, sediment, CTO & UV',
    icon: Icons.filter_alt_rounded,
  ),
  spareParts(
    label: 'Spare Parts',
    shortLabel: 'Spare Parts',
    subtitle: 'Valves, SMPS, tanks & TDS tools',
    icon: Icons.build_circle_rounded,
  );

  const ProductCategory({
    required this.label,
    required this.shortLabel,
    required this.subtitle,
    required this.icon,
  });

  final String label;
  final String shortLabel;
  final String subtitle;
  final IconData icon;

  static ProductCategory fromString(String? value) {
    return ProductCategory.values.firstWhere(
      (c) => c.name == value || c.label.toLowerCase() == value?.toLowerCase(),
      orElse: () => ProductCategory.waterPurifiers,
    );
  }
}

/// Product domain model with retail & wholesale INR pricing and stock tracking.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.retailPriceInr,
    required this.wholesalePriceInr,
    required this.imagePath,
    required this.stockQuantity,
    required this.sku,
    required this.specBadge,
    this.warrantyMonths = 12,
    this.dealerMoq = 5,
    this.rating = 4.6,
    this.reviewCount = 48,
    this.highlights = const [],
  });

  final String id;
  final String name;
  final ProductCategory category;
  final String description;
  // Firestore rules compare nested order maps with type-sensitive equality.
  // Preserve catalog integers and doubles until computing a display total.
  final num retailPriceInr;
  final num wholesalePriceInr;
  final String imagePath;
  final int stockQuantity;
  final String sku;
  final String specBadge;
  final int warrantyMonths;
  final int dealerMoq;
  final double rating;
  final int reviewCount;
  final List<String> highlights;

  bool get inStock => stockQuantity > 0;

  num priceForRole(UserRole role) {
    return role == UserRole.dealer ? wholesalePriceInr : retailPriceInr;
  }

  double get dealerSavingsPerUnit =>
      (retailPriceInr - wholesalePriceInr).clamp(0, double.infinity).toDouble();

  int get dealerDiscountPercent {
    if (retailPriceInr <= 0) return 0;
    return ((dealerSavingsPerUnit / retailPriceInr) * 100).round();
  }

  Product copyWith({int? stockQuantity}) {
    return Product(
      id: id,
      name: name,
      category: category,
      description: description,
      retailPriceInr: retailPriceInr,
      wholesalePriceInr: wholesalePriceInr,
      imagePath: imagePath,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      sku: sku,
      specBadge: specBadge,
      warrantyMonths: warrantyMonths,
      dealerMoq: dealerMoq,
      rating: rating,
      reviewCount: reviewCount,
      highlights: highlights,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category.name,
      'description': description,
      'retailPriceInr': retailPriceInr,
      'wholesalePriceInr': wholesalePriceInr,
      'imagePath': imagePath,
      'stockQuantity': stockQuantity,
      'sku': sku,
      'specBadge': specBadge,
      'warrantyMonths': warrantyMonths,
      'dealerMoq': dealerMoq,
      'rating': rating,
      'reviewCount': reviewCount,
      'highlights': highlights,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      category: ProductCategory.fromString(map['category'] as String?),
      description: map['description'] as String? ?? '',
      retailPriceInr: map['retailPriceInr'] as num? ?? 0,
      wholesalePriceInr: map['wholesalePriceInr'] as num? ?? 0,
      imagePath: map['imagePath'] as String? ?? '',
      stockQuantity: map['stockQuantity'] as int? ?? 0,
      sku: map['sku'] as String? ?? '',
      specBadge: map['specBadge'] as String? ?? '',
      warrantyMonths: map['warrantyMonths'] as int? ?? 12,
      dealerMoq: map['dealerMoq'] as int? ?? 5,
      rating: (map['rating'] as num?)?.toDouble() ?? 4.5,
      reviewCount: map['reviewCount'] as int? ?? 0,
      highlights: List<String>.from(map['highlights'] as List? ?? const []),
    );
  }
}
