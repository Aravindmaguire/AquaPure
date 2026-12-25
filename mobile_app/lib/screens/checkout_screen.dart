import 'delivery_map.dart';
import '../models/delivery_pin.dart';

import 'package:flutter/foundation.dart'
    show kDebugMode, debugPrint, debugPrintStack;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/test_payment_service.dart';
import '../services/firestore_store.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/order_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/price_summary_card.dart';
import '../widgets/status_badge.dart';
import 'order_history_screen.dart';

/// Test-mode payments and legacy simulated checkout.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _addressController;
  DeliveryPin? _pin;
  late final TextEditingController _phoneController;
  late String _selectedPayment;
  static const _razorpay = 'Razorpay (test mode)';
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _addressController = TextEditingController(
      text: user != null ? '${user.address}, ${user.city}' : '',
    );
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _selectedPayment =
        paymentsConfigured && context.read<CatalogProvider>().cloud
        ? _razorpay
        : user?.isDealer == true
        ? 'Dealer Net-30 Credit (Simulated)'
        : 'Simulated UPI';
  }

  @override
  void dispose() {
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    final catalog = context.read<CatalogProvider>();
    final orderProvider = context.read<OrderProvider>();

    final user = auth.currentUser;
    if (_paying ||
        user == null ||
        cart.isEmpty ||
        orderProvider.isPlacingOrder) {
      return;
    }
    if (cart.items.length > 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Use up to 8 different products per order. Bulk quantities are supported.',
          ),
        ),
      );
      return;
    }
    final role = user.role;
    try {
      if (_selectedPayment == _razorpay) {
        final payment = orderProvider.testPayment;
        setState(() => _paying = true);
        try {
          final id = await payment.pay(
            user: user,
            items: cart.items,
            expectedPaise: (cart.grandTotalInr(role) * 100).round(),
            address: _addressController.text,
            phone: _phoneController.text,
            pin: _pin,
          );
          final verified = await FirestoreOrders.verifiedOrder(user.id, id);
          if (!mounted ||
              auth.currentUser?.id != user.id ||
              payment != orderProvider.testPayment) {
            return;
          }
          orderProvider.testPayment = TestPaymentService();
          if (payment.matchesCart) cart.clear();
          setState(() => _paying = false);
          await _showOrderSuccessDialog(verified);
        } finally {
          if (mounted) setState(() => _paying = false);
        }
        return;
      }
      final order = await orderProvider.placeSimulatedOrder(
        user: user,
        cartItems: cart.items,
        subtotalInr: cart.subtotalInr(role),
        gstInr: cart.gstInr(role),
        shippingInr: cart.shippingFeeInr(role),
        totalInr: cart.grandTotalInr(role),
        dealerSavingsInr: cart.dealerSavingsInr(role),
        deliveryAddress: _addressController.text,
        pin: _pin,
        paymentMethod: _selectedPayment,
      );

      if (!catalog.cloud) catalog.decrementStockForOrder(order.items);
      cart.clear();

      if (!mounted) return;
      await _showOrderSuccessDialog(order);
    } on PaymentProblem catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error, stack) {
      if (kDebugMode) {
        debugPrint("[checkout] Submission failed: ${error.runtimeType}");
        debugPrintStack(stackTrace: stack, maxFrames: 6);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              orderProvider.testPayment.awaitingVerification
                  ? 'Verification interrupted. Retry verification without paying again.'
                  : 'Could not submit order. Check your connection, price and stock before retrying.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _showOrderSuccessDialog(OrderModel order) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.successSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 36,
                color: AppColors.success,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              order.isSimulated
                  ? 'Simulated Order Placed!'
                  : 'Test payment verified',
              style: Theme.of(dialogContext).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Order ${order.id} for ${AppFormatters.formatInr(order.totalInr)} '
              '(${order.totalUnits} units) has been saved to your order history.',
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            StatusBadge(
              compact: true,
              label: order.isSimulated
                  ? 'Simulated Transaction • No Real Charge'
                  : 'Razorpay test • No real charge',
              color: AppColors.aqua,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Back to App'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => const OrderHistoryScreen(),
                ),
              );
            },
            child: const Text('View Orders'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final cart = context.watch<CartProvider>();
    final orderProvider = context.watch<OrderProvider>();

    final role = auth.currentRole;
    final isDealer = role == UserRole.dealer;

    final cloud = context.watch<CatalogProvider>().cloud;
    final retry = orderProvider.testPayment.awaitingVerification;
    final processing = _paying || orderProvider.isPlacingOrder;
    final paymentMethods = <String>[
      if (cloud) _razorpay,
      if (isDealer) 'Dealer Net-30 Credit (Simulated)',
      'Simulated UPI',
      'Simulated Debit / Credit Card',
      'Cash on Delivery (Simulated)',
    ];

    final subtotal = cart.subtotalInr(role);
    final savings = cart.dealerSavingsInr(role);
    final shipping = cart.shippingFeeInr(role);
    final gst = cart.gstInr(role);
    final grandTotal = cart.grandTotalInr(role);

    return PopScope(
      canPop: !processing,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _selectedPayment == _razorpay
                ? 'Test checkout'
                : 'Simulated Checkout',
          ),
        ),
        body: AbsorbPointer(
          absorbing: processing || retry,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                SimulatedModeNotice(
                  message: retry
                      ? 'Retry verification for your previous checkout. This will not start a new payment.'
                      : _selectedPayment == _razorpay
                      ? 'Razorpay test mode • Use test payment details only. No real money will be charged.'
                      : 'Simulated checkout • Your order will be saved to your account. No payment will be taken.',
                ),
                const SizedBox(height: 16),

                Text('Delivery Details', style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _addressController,
                  maxLines: 2,
                  validator: (v) =>
                      AppValidators.requiredField(v, label: 'Delivery address'),
                  decoration: const InputDecoration(
                    labelText: 'Delivery Address',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.map_outlined),
                        label: Text(
                          _pin == null
                              ? 'Choose on map (optional)'
                              : 'Edit delivery pin',
                        ),
                        onPressed: () async {
                          final point = await Navigator.of(context)
                              .push<DeliveryPin>(
                                MaterialPageRoute(
                                  builder: (_) => DeliveryMap(initial: _pin),
                                ),
                              );
                          if (mounted && point != null) {
                            setState(() => _pin = point);
                          }
                        },
                      ),
                    ),
                    if (_pin != null)
                      IconButton(
                        tooltip: 'Remove pin',
                        onPressed: () => setState(() => _pin = null),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                if (_pin != null) Text(_pin!.label),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  validator: AppValidators.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact Phone',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),

                const SizedBox(height: 20),
                Text('Payment Method', style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: paymentMethods.map((method) {
                      final selected = _selectedPayment == method;
                      return ListTile(
                        enabled: method != _razorpay || paymentsConfigured,
                        subtitle: method == _razorpay && !paymentsConfigured
                            ? const Text(
                                'Payment server URL required in this build.',
                              )
                            : null,
                        onTap: () => setState(() => _selectedPayment = method),
                        leading: Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outline,
                        ),
                        title: Text(
                          method,
                          style: TextStyle(
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 20),
                Text(
                  'Order Items (${cart.distinctItemCount})',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: cart.items
                          .map(
                            (item) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${item.quantity} × ${item.product.name}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    AppFormatters.formatInr(
                                      item.lineTotal(role),
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                PriceSummaryCard(
                  role: role,
                  subtotalInr: subtotal,
                  dealerSavingsInr: savings,
                  shippingInr: shipping,
                  gstInr: gst,
                  grandTotalInr: grandTotal,
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.dividerColor)),
            ),
            child: ElevatedButton(
              onPressed: processing || cart.isEmpty ? null : _submitOrder,
              child: processing
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      retry
                          ? 'Retry verification'
                          : _selectedPayment == _razorpay
                          ? 'Pay in test mode • ${AppFormatters.formatInr(grandTotal)}'
                          : 'Place Simulated Order • ${AppFormatters.formatInr(grandTotal)}',
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
