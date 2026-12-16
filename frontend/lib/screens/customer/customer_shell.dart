import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/providers/auth_provider.dart';
import '../../screens/customer/home_screen.dart';
import '../../screens/customer/orders_screen.dart';
import '../../screens/customer/profile_screen.dart';
import '../../screens/customer/tracking_screen.dart';

/// Bottom navigation shell for customers.
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _selectedIndex = 0;
  // Lazy-build tabs: only build a tab after it is first opened, then keep it alive.
  late final List<Widget> _tabs = <Widget>[
    const CustomerHomeScreen(),
    const SizedBox.shrink(),
    const SizedBox.shrink(),
    const SizedBox.shrink(),
  ];
  late final List<bool> _built = <bool>[true, false, false, false];

  Widget _buildTab(int index) {
    if (_built[index]) return _tabs[index];
    _built[index] = true;
    switch (index) {
      case 1:
        _tabs[index] = const CustomerOrdersScreen(showBack: false);
        break;
      case 2:
        _tabs[index] = const TrackingScreen();
        break;
      case 3:
        _tabs[index] = const ProfileScreen();
        break;
      default:
        _tabs[index] = const CustomerHomeScreen();
    }
    return _tabs[index];
  }

  void _onItemTapped(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _buildTab(index);
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isAuthenticated) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    // Ensure selected tab is built (home is built by default).
    _buildTab(_selectedIndex);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _selectedIndex,
        children: _tabs,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 4,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textMuted,
        selectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long_rounded),
            label: 'Pesanan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.local_laundry_service_outlined),
            activeIcon: Icon(Icons.local_laundry_service_rounded),
            label: 'Pelacakan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
