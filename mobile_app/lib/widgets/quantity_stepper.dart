import 'package:material_ui/material_ui.dart';

/// Reusable +/- quantity stepper with optional dealer bulk increment chips.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.maxQuantity,
    required this.onDecrement,
    required this.onIncrement,
    this.compact = false,
  });

  final int quantity;
  final int maxQuantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = compact ? 32.0 : 38.0;
    final buttonWidth = compact ? 30.0 : 36.0;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: buttonWidth,
            height: height,
            child: IconButton(
              padding: EdgeInsets.zero,
              iconSize: compact ? 16 : 18,
              onPressed: onDecrement,
              tooltip: 'Decrease quantity',
              icon: Icon(
                quantity <= 1 ? Icons.delete_outline_rounded : Icons.remove,
              ),
            ),
          ),
          Container(
            constraints: BoxConstraints(minWidth: compact ? 28 : 36),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: Text(
                '$quantity',
                key: ValueKey(quantity),
                style: TextStyle(
                  fontSize: compact ? 13 : 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(
            width: buttonWidth,
            height: height,
            child: IconButton(
              padding: EdgeInsets.zero,
              iconSize: compact ? 16 : 18,
              onPressed: quantity < maxQuantity ? onIncrement : null,
              tooltip: 'Increase quantity',
              icon: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }
}
