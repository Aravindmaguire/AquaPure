import 'package:material_ui/material_ui.dart';

import '../models/product_model.dart';

/// Horizontal scrollable category filter chip strip.
class CategoryChipBar extends StatelessWidget {
  const CategoryChipBar({
    super.key,
    required this.selectedCategory,
    required this.onSelect,
    this.totalCount = 52,
    this.categoryCounts,
  });

  final ProductCategory? selectedCategory;
  final ValueChanged<ProductCategory?> onSelect;
  final int totalCount;
  final Map<ProductCategory, int>? categoryCounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _buildChip(
            context: context,
            theme: theme,
            label: 'All ($totalCount)',
            icon: Icons.apps_rounded,
            selected: selectedCategory == null,
            onTap: () => onSelect(null),
          ),
          ...ProductCategory.values.map((category) {
            final count = categoryCounts?[category];
            final text = count != null
                ? '${category.shortLabel} ($count)'
                : category.shortLabel;
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _buildChip(
                context: context,
                theme: theme,
                label: text,
                icon: category.icon,
                selected: selectedCategory == category,
                onTap: () => onSelect(category),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildChip({
    required BuildContext context,
    required ThemeData theme,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? theme.colorScheme.primary : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.secondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
