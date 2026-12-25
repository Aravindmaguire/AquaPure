import 'services/push_service.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/order_provider.dart';
import 'providers/service_booking_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/splash_screen.dart';
import 'services/firebase_account.dart';
import 'services/firestore_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
  PushService.instance.start();
  final auth = AuthProvider(authService: FirebaseAccount());
  runApp(
    AquaPureApp(
      auth: auth,
      catalog: CatalogProvider(catalogService: FirestoreCatalog()),
      orders: OrderProvider(orderService: FirestoreOrders()),
      bookings: ServiceBookingProvider(service: FirestoreBookings()),
      home: SplashScreen(restore: auth.restore()),
    ),
  );
}

class AquaPureApp extends StatelessWidget {
  const AquaPureApp({
    super.key,
    required this.auth,
    required this.catalog,
    required this.home,
    required this.orders,
    required this.bookings,
  });
  final Widget home;
  final AuthProvider auth;
  final CatalogProvider catalog;
  final OrderProvider orders;
  final ServiceBookingProvider bookings;
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider(create: (_) => auth),
      ChangeNotifierProvider(create: (_) => catalog),
      ChangeNotifierProvider(create: (_) => CartProvider()),
      ChangeNotifierProvider(create: (_) => orders),
      ChangeNotifierProvider(create: (_) => bookings),
    ],
    child: Consumer<ThemeProvider>(
      builder: (context, theme, _) => MaterialApp(
        title: 'AquaPure',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: theme.themeMode,
        home: home,
      ),
    ),
  );
}
