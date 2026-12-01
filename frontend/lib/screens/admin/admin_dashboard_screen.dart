import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/providers/admin_provider.dart';
import '../../data/providers/auth_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/order_card.dart';
import '../../widgets/stat_card.dart';
import 'admin_order_detail_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Future<void> _load() => context.read<AdminProvider>().fetchDashboard();

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final user = context.watch<AuthProvider>().user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'logout') {
                final auth = context.read<AuthProvider>();
                final confirmed = await _confirmLogout();
                if (!confirmed || !mounted) return;
                await auth.logout();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'logout', child: Text('Keluar')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: _buildBody(admin, user?.name ?? 'Admin'),
      ),
    );
  }

  Widget _buildBody(AdminProvider admin, String name) {
    if (admin.loading && admin.stats.isEmpty) {
      return const LoadingState(message: 'Memuat dashboard...');
    }
    if (admin.error != null && admin.stats.isEmpty) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Gagal memuat dashboard',
        subtitle: admin.error,
        actionLabel: 'Coba Lagi',
        onAction: _load,
      );
    }

    final revenue = admin.statDouble('revenue');

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Halo, $name 👋',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Kelola pesanan dan pantau operasional laundry.',
                        style: TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 14),
                    Text(AppFormatters.formatCurrency(revenue),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    const Text('Total pendapatan (selesai)',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.insights_rounded, color: Colors.white, size: 32),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _grid(admin),
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(
              child: Text('Pesanan Terbaru',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Text('${admin.recentOrders.length} item',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 10),
        if (admin.recentOrders.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada pesanan',
              subtitle: 'Pesanan baru akan muncul di sini.',
            ),
          )
        else
          ...admin.recentOrders.map(
            (o) => OrderCard(
              order: o,
              showCustomer: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AdminOrderDetailScreen(orderId: o.id)),
              ).then((_) => _load()),
            ),
          ),
      ],
    );
  }

  Widget _grid(AdminProvider admin) {
    final items = <_Stat>[
      _Stat('Total Pesanan', admin.stat('total_orders'), Icons.receipt_long_rounded, AppColors.primary),
      _Stat('Pesanan Baru', admin.stat('new_orders'), Icons.fiber_new_rounded, const Color(0xFF7C3AED)),
      _Stat('Sedang Diproses', admin.stat('in_progress'), Icons.local_laundry_service_rounded, AppColors.warning),
      _Stat('Siap Diambil', admin.stat('ready_for_pickup'), Icons.check_circle_rounded, AppColors.success),
      _Stat('Selesai', admin.stat('completed'), Icons.done_all_rounded, const Color(0xFF15803D)),
      _Stat('Hari Ini', admin.stat('orders_today'), Icons.today_rounded, AppColors.secondary),
      _Stat('Pelanggan', admin.stat('total_customers'), Icons.groups_rounded, AppColors.primaryDark),
      _Stat('Layanan', admin.stat('total_services'), Icons.cleaning_services_rounded, AppColors.info),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.6,
      ),
      itemBuilder: (context, i) {
        final s = items[i];
        return StatCard(label: s.label, value: '${s.value}', icon: s.icon, color: s.color);
      },
    );
  }

  Future<bool> _confirmLogout() async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Sesi admin Anda akan diakhiri.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    return res ?? false;
  }
}

class _Stat {
  const _Stat(this.label, this.value, this.icon, this.color);
  final String label;
  final int value;
  final IconData icon;
  final Color color;
}

