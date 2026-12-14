import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/order.dart';
import '../../data/providers/auth_provider.dart';
import '../../data/providers/customer_dashboard_provider.dart';
import '../../data/providers/order_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/order_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';
import '../order/order_detail_screen.dart';
import '../order/create_order_screen.dart';
import 'orders_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CustomerDashboardProvider>().fetch();
    });
  }

  void _openOrder(Order order) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: order.id)),
    ).then((_) {
      if (mounted) context.read<CustomerDashboardProvider>().fetch(silent: true);
    });
  }

  Future<void> _refresh() async {
    await context.read<CustomerDashboardProvider>().fetch(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final dashboard = context.watch<CustomerDashboardProvider>();
    final user = auth.user;
    final name = user?.name ?? 'Pelanggan';
    final greeting = _greeting();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 132,
              backgroundColor: AppColors.background,
              surfaceTintColor: AppColors.background,
              actions: [
                IconButton(
                  tooltip: 'Segarkan',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
                    ),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(24),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      greeting,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFFBFDBFE),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: Colors.white,
                                child: Text(
                                  user?.initials ?? 'U',
                                  style: const TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (dashboard.loading && dashboard.stats.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: LoadingState(),
                    )
                  else ...[
                    _statsGrid(dashboard),
                    const SizedBox(height: 24),
                    _activeSection(dashboard),
                    const SizedBox(height: 24),
                    _recentSection(dashboard),
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final dashboard = context.read<CustomerDashboardProvider>();
          final orders = context.read<CustomerOrderProvider>();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
          ).then((_) {
            dashboard.fetch(silent: true);
            orders.fetchOrders();
          });
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Pesanan Baru'),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi ☀️';
    if (hour < 15) return 'Selamat siang 🌤';
    if (hour < 19) return 'Selamat sore 🌇';
    return 'Selamat malam 🌙';
  }

  Widget _statsGrid(CustomerDashboardProvider dashboard) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total Pesanan',
                value: '${dashboard.stat('total_orders')}',
                icon: Icons.receipt_long_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Pesanan Aktif',
                value: '${dashboard.stat('active_orders')}',
                icon: Icons.autorenew_rounded,
                color: AppColors.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Sedang Diproses',
                value: '${dashboard.stat('in_progress')}',
                icon: Icons.local_laundry_service_rounded,
                color: AppColors.warning,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Siap Diambil',
                value: '${dashboard.stat('ready_for_pickup')}',
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Pesanan Selesai',
                value: '${dashboard.stat('completed')}',
                icon: Icons.done_all_rounded,
                color: const Color(0xFF15803D),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Baru Masuk',
                value: '${dashboard.stat('new_orders')}',
                icon: Icons.fiber_new_rounded,
                color: const Color(0xFF7C3AED),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _activeSection(CustomerDashboardProvider dashboard) {
    if (dashboard.activeOrders.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.celebration_rounded, color: AppColors.success),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Tidak ada pesanan aktif. Semua cucian Anda selesai!',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Pesanan Aktif',
          subtitle: 'Pantau progres pencucian Anda',
          actionLabel: 'Lihat Semua',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CustomerOrdersScreen(showBack: true)),
          ),
        ),
        ...dashboard.activeOrders.map(
          (order) => OrderCard(
            order: order,
            onTap: () => _openOrder(order),
          ),
        ),
      ],
    );
  }

  Widget _recentSection(CustomerDashboardProvider dashboard) {
    if (dashboard.recentOrders.isEmpty) {
      return EmptyState(
        icon: Icons.local_laundry_service_rounded,
        title: 'Belum ada pesanan',
        subtitle: 'Buat pesanan pertama Anda dan pantau prosesnya di sini.',
        actionLabel: 'Buat Pesanan',
        onAction: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Pesanan Terbaru',
          subtitle: '5 pesanan terakhir Anda',
        ),
        ...dashboard.recentOrders.map(
          (order) => OrderCard(order: order, onTap: () => _openOrder(order)),
        ),
      ],
    );
  }
}


