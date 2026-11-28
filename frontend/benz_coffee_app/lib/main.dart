import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'data/api/api_client.dart';
import 'presentation/screens/auth_screen.dart';
import 'presentation/screens/connect_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient.loadToken();

  // If the server ever rejects the token (revoked, expired), go back to device setup.
  ApiClient.onUnauthorized = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ConnectScreen()),
      (_) => false,
    );
  };

  runApp(const BenzCoffeeApp());
}

class BenzCoffeeApp extends StatelessWidget {
  const BenzCoffeeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BENZ Coffee Management System',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: BenzTheme.themeData,
      home: ApiClient.isConnected ? const AuthScreen() : const ConnectScreen(),
    );
  }
}