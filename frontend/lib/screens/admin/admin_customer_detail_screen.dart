import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/order.dart';
import '../../data/providers/admin_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/order_card.dart';
import '../../widgets/stat_card.dart';
import 'admin_create_order_screen.dart';
import 'admin_order_detail_screen.dart';

class AdminCustomerDetailScreen extends StatefulWidget {
  const AdminCustomerDetailScreen({super.key, required this.customerId});

  final int customerId;

  @override
  State<AdminCustomerDetailScreen> createState() => _AdminCustomerDetailScreenState();
}

class _AdminCustomerDetailScreenState extends State<AdminCustomerDetailScreen> {
  void _load() => context.read<AdminProvider>().fetchCustomerDetail(widget.customerId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _openDetail(Order order) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AdminOrderDetailScreen(orderId: order.id)))
        .then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final detail = provider.customerDetail;
    final matching = detail?.customer.id == widget.customerId;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Detail Pelanggan'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
      ]),
      floatingActionButton: matching
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AdminCreateOrderScreen(
                    initialCustomerId: detail!.customer.id,
                  ),
                ),
              ),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Buat Pesanan'),
            )
          : null,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async => _load(),
        child: _buildBody(provider, detail, matching),
      ),
    );
  }

  Widget _buildBody(AdminProvider provider, dynamic detail, bool matching) {
    if (provider.loading && !matching) {
      return const LoadingState(message: 'Memuat pelanggan...');
    }
    if (!matching || detail == null) {
      return EmptyState(
        icon: Icons.person_search_rounded,
        title: 'Pelanggan tidak ditemukan',
        subtitle: provider.error,
        actionLabel: 'Coba Lagi',
        onAction: _load,
      );
    }

    final customer = detail.customer;
    final orders = detail.orders as List<Order>;
    final stats = detail.stats as Map<String, dynamic>;
    int statInt(String key) => (stats[key] as num?)?.toInt() ?? 0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: Colors.white,
                child: Text(
                  customer.initials,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(customer.name,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(customer.email, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              if (customer.phone != null && customer.phone!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(customer.phone!, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
              if (customer.address != null && customer.address!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  customer.address!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'Terdaftar ${AppFormatters.formatDate(customer.createdAt)}',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total Pesanan',
                value: '${statInt('total_orders')}',
                icon: Icons.receipt_long_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Sedang Diproses',
                value: '${statInt('active')}',
                icon: Icons.autorenew_rounded,
                color: AppColors.warning,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Selesai',
                value: '${statInt('completed')}',
                icon: Icons.done_all_rounded,
                color: AppColors.success,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: Text('Riwayat Pesanan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Text('${orders.length} item', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 10),
        if (orders.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada pesanan',
              subtitle: 'Pesanan pelanggan ini akan tampil di sini.',
            ),
          )
        else
          ...orders.map((order) => OrderCard(order: order, onTap: () => _openDetail(order))),
      ],
    );
  }
}

