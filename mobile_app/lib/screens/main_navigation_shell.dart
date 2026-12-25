import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/product_model.dart';
import '../providers/auth_provider.dart';
import '../providers/order_provider.dart';
import '../providers/service_booking_provider.dart';
import 'login_screen.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import 'cart_screen.dart';
import 'catalog_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'service_booking_screen.dart';

/// Root authenticated scaffold with 5-tab Material 3 bottom navigation bar.
class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  bool? _dealer;
  bool _leaving = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    if (user == null) {
      if (_leaving) return;
      _leaving = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<CartProvider>().clear();
        context.read<OrderProvider>().reset();
        context.read<ServiceBookingProvider>().reset();
        context.read<CatalogProvider>().clearSession();
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      });
      return;
    }
    if (_dealer == user.isDealer) return;
    final changed = _dealer != null;
    _dealer = user.isDealer;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || auth.currentUser?.id != user.id) return;
      if (changed) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        context.read<CartProvider>().clear();
      }
      context.read<CatalogProvider>().activate(user.isDealer);
      context.read<OrderProvider>().loadOrders(user.id);
      context.read<ServiceBookingProvider>().loadBookings(user.id);
    });
  }

  void _switchTab(int index, {ProductCategory? filterCategory}) {
    if (filterCategory != null) {
      context.read<CatalogProvider>().selectCategory(filterCategory);
    }
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.select<CartProvider, int>(
      (cart) => cart.totalUnitCount,
    );

    final pages = [
      HomeScreen(
        onOpenCatalog: ({ProductCategory? category}) =>
            _switchTab(1, filterCategory: category),
        onOpenCart: () => _switchTab(2),
        onOpenServices: () => _switchTab(3),
      ),
      CatalogScreen(onOpenCart: () => _switchTab(2)),
      CartScreen(onBrowseCatalog: () => _switchTab(1)),
      ServiceBookingScreen(
        key: ValueKey(context.watch<AuthProvider>().currentUser?.id),
      ),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: Column(
        children: [
          if (context.watch<CatalogProvider>().loading)
            const SafeArea(bottom: false, child: LinearProgressIndicator()),
          if (context.watch<CatalogProvider>().failed ||
              context.watch<OrderProvider>().syncFailed ||
              context.watch<ServiceBookingProvider>().syncFailed)
            SafeArea(
              bottom: false,
              child: MaterialBanner(
                content: const Text('Could not sync your account.'),
                actions: [
                  TextButton(
                    onPressed: () {
                      final uid = context.read<AuthProvider>().currentUser!.id;
                      context.read<CatalogProvider>().refreshCatalog();
                      context.read<OrderProvider>().loadOrders(uid);
                      context.read<ServiceBookingProvider>().loadBookings(uid);
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: IndexedStack(index: _currentIndex, children: pages),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) => _switchTab(index),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Catalog',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: cartCount > 0,
                label: Text('$cartCount'),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: cartCount > 0,
                label: Text('$cartCount'),
                child: const Icon(Icons.shopping_bag_rounded),
              ),
              label: 'Cart',
            ),
            const NavigationDestination(
              icon: Icon(Icons.build_outlined),
              selectedIcon: Icon(Icons.build_rounded),
              label: 'Services',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
