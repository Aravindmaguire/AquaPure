import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

import '../services/confirmation_service.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/order_provider.dart';
import '../providers/service_booking_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/status_badge.dart';

import 'order_history_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _showEditAddressDialog(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;
    if (user == null) return;

    final addressController = TextEditingController(text: user.address);
    final cityController = TextEditingController(text: user.city);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update Delivery Address'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: addressController,
              decoration: const InputDecoration(labelText: 'Street Address'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cityController,
              decoration: const InputDecoration(labelText: 'City'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await auth.updateDeliveryAddress(
                  address: addressController.text,
                  city: cityController.text,
                );
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not save address. Check both fields and try again.',
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final orderCount = context.watch<OrderProvider>().orders.length;
    final bookingCount = context
        .watch<ServiceBookingProvider>()
        .bookings
        .length;

    final user = auth.currentUser;
    final isDealer = auth.isDealer;

    return Scaffold(
      appBar: AppBar(title: const Text('Account & Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Profile Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.deepBlue,
                    child: Text(
                      (user?.name.isNotEmpty == true ? user!.name[0] : 'A')
                          .toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Guest User',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? 'Not signed in',
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (Confirmations.offerVerification)
                          TextButton(
                            onPressed: () async {
                              final account = FirebaseAuth.instance.currentUser;
                              if (account == null || account.uid != user?.id) {
                                return;
                              }
                              String message;
                              try {
                                await account.reload();
                                if (FirebaseAuth
                                        .instance
                                        .currentUser
                                        ?.emailVerified ==
                                    true) {
                                  message = 'Email already verified.';
                                } else {
                                  await account.sendEmailVerification();
                                  message = 'Check your inbox for the verification link.';
                                }
                              } catch (_) {
                                message = 'Unable to send verification. Please try again later.';
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(message)),
                                );
                              }
                            },
                            child: const Text('Verify email'),
                          ),
                        const SizedBox(height: 8),
                        StatusBadge(
                          compact: true,
                          label: isDealer
                              ? 'Authorized Dealer (Wholesale)'
                              : 'Customer Account (Retail)',
                          icon: isDealer
                              ? Icons.storefront_rounded
                              : Icons.person_outline_rounded,
                          color: isDealer
                              ? AppColors.aqua
                              : theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (isDealer && user != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dealership Credentials',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Business: ${user.businessName ?? 'Authorized Partner'}',
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (user.gstNumber != null && user.gstNumber!.isNotEmpty)
                      Text(
                        'GSTIN: ${user.gstNumber}',
                        style: theme.textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),
          Text('Preferences & Mode', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    themeProvider.isDarkMode
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                  ),
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Deep navy & aqua low-light appearance'),
                  value: themeProvider.isDarkMode,
                  onChanged: themeProvider.setDarkMode,
                ),
                if (user?.dealerStatus == 'pending')
                  const ListTile(
                    leading: Icon(Icons.hourglass_top),
                    title: Text('Dealer approval pending'),
                    subtitle: Text('Retail pricing applies until approval.'),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          Text('Orders & Support', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('Order History'),
                  subtitle: Text('$orderCount order(s) recorded'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const OrderHistoryScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.handyman_outlined),
                  title: const Text('Scheduled Service Visits'),
                  subtitle: Text('$bookingCount service booking(s)'),
                  trailing: const Icon(Icons.info_outline_rounded, size: 18),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('Saved Delivery Address'),
                  subtitle: Text(
                    user != null
                        ? '${user.address}, ${user.city}'
                        : 'No address saved',
                  ),
                  trailing: const Text('Edit'),
                  onTap: () => _showEditAddressDialog(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed: () async {
              await auth.signOut();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}
