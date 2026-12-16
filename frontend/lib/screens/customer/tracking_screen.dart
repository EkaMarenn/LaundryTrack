import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/providers/customer_dashboard_provider.dart';
import '../../widgets/empty_state.dart';
import '../order/order_detail_screen.dart';

/// Tracking tab: pick an active order and see its live progress without
/// duplicating scaffolds (reuses OrderDetailScreen in embedded mode).
class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  int? _selectedId;

  void _load() => context.read<CustomerDashboardProvider>().fetch(silent: true);

  @override
  void initState() {
    super.initState();
    // Dashboard is already fetched by HomeScreen on login/startup.
    // Only fetch here as a fallback when data is missing and nothing is loading.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final dashboard = context.read<CustomerDashboardProvider>();
      if (dashboard.activeOrders.isEmpty && dashboard.recentOrders.isEmpty && !dashboard.loading) {
        _load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<CustomerDashboardProvider>();
    final activeOrders = dashboard.activeOrders;

    if (dashboard.loading && activeOrders.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (activeOrders.isEmpty) {
      return EmptyState(
        icon: Icons.route_rounded,
        title: 'Tidak ada pesanan aktif',
        subtitle:
            'Belum ada cucian yang sedang diproses. Buat pesanan baru untuk mulai melacak.',
        actionLabel: 'Segarkan',
        onAction: _load,
      );
    }

    final selectedId = (_selectedId != null && activeOrders.any((o) => o.id == _selectedId))
        ? _selectedId!
        : activeOrders.first.id;
    final selectedOrder = activeOrders.firstWhere((o) => o.id == selectedId, orElse: () => activeOrders.first);

    return Column(
      children: [
        Container(
          color: AppColors.background,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pesanan Aktif',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: activeOrders.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final order = activeOrders[index];
                    final selected = order.id == selectedId;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedId = order.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.primary : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected ? AppColors.primary : AppColors.border,
                          ),
                        ),
                        child: Text(
                          order.orderNumber,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: OrderDetailScreen(
            key: ValueKey(selectedOrder.id),
            orderId: selectedOrder.id,
            embedded: true,
          ),
        ),
      ],
    );
  }
}
