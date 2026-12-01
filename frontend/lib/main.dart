import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'config/app_colors.dart';
import 'config/app_theme.dart';
import 'data/api_client.dart';
import 'data/providers/admin_provider.dart';
import 'data/providers/auth_provider.dart';
import 'data/providers/customer_dashboard_provider.dart';
import 'data/providers/order_provider.dart';
import 'data/providers/service_provider.dart';
import 'data/repositories/admin_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/order_repository.dart';
import 'data/repositories/service_repository.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/login_screen.dart';
import 'screens/customer/customer_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Required for DateFormat with the id_ID locale.
  await initializeDateFormatting('id_ID', null);

  await ApiClient().init();
  runApp(const LaundryTrackApp());
}

class LaundryTrackApp extends StatelessWidget {
  const LaundryTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    final apiClient = ApiClient();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(repository: AuthRepository(apiClient))..init(),
        ),
        ChangeNotifierProvider(
          create: (_) => CustomerDashboardProvider(repository: OrderRepository(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => CustomerOrderProvider(repository: OrderRepository(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => ServiceProvider(repository: ServiceRepository(apiClient)),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminProvider(repository: AdminRepository(apiClient)),
        ),
      ],
      child: MaterialApp(
        title: 'LaundryTrack',
        debugShowCheckedModeBanner: false,
        theme: appTheme,
        home: const _RootGate(),
      ),
    );
  }
}

/// Chooses the correct entry point based on the authentication state.
class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  Timer? _postLoginSplashTimer;
  bool _holdingPostLoginSplash = false;

  @override
  void dispose() {
    _postLoginSplashTimer?.cancel();
    super.dispose();
  }

  void _schedulePostLoginSplashClear(AuthProvider auth) {
    if (_holdingPostLoginSplash) return;
    _holdingPostLoginSplash = true;
    _postLoginSplashTimer?.cancel();
    _postLoginSplashTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      auth.clearJustLoggedIn();
      setState(() => _holdingPostLoginSplash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    switch (auth.state) {
      case AuthState.initial:
        return const _SplashScreen();
      case AuthState.authenticated:
        if (auth.justLoggedIn || _holdingPostLoginSplash) {
          if (auth.justLoggedIn && !_holdingPostLoginSplash) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _schedulePostLoginSplashClear(auth);
            });
          }
          return const _SplashScreen();
        }
        return auth.isAdmin ? const AdminShell() : const CustomerShell();
      case AuthState.guest:
      case AuthState.loading:
        _postLoginSplashTimer?.cancel();
        _holdingPostLoginSplash = false;
        return const LoginScreen();
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.local_laundry_service_rounded,
                color: Colors.white,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'LaundryTrack',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Lacak cucian Anda dengan mudah',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 30),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

