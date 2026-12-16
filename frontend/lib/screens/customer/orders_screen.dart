import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/order.dart';
import '../../data/providers/order_provider.dart';
import '../../utils/order_stages.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/order_card.dart';
import '../order/order_detail_screen.dart';

class CustomerOrdersScreen extends StatefulWidget {
  const CustomerOrdersScreen({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<CustomerOrdersScreen> createState() => _CustomerOrdersScreenState();
}

class _CustomerOrdersScreenState extends State<CustomerOrdersScreen> {
  String? _selectedStatus;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      context.read<CustomerOrderProvider>().loadMore();
    }
  }

  void _load() {
    final provider = context.read<CustomerOrderProvider>();

    provider.fetchOrders(status: _selectedStatus);
  }

  void _openOrder(Order order) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: order.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerOrderProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBack,
        title: const Text(
          'Pesanan Saya',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
        ),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilters(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => provider.fetchOrders(status: _selectedStatus),
              color: AppColors.primary,
              child: _buildBody(provider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    final filters = <(String?, String)>[
      (null, 'Semua'),
      ...OrderStages.all.map((s) => (s, OrderStages.labelOf(s))),
    ];

    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Row(
          children: [
            for (int index = 0; index < filters.length; index++) ...[
              if (index > 0) const SizedBox(width: 8),
              Builder(builder: (context) {
                final filter = filters[index];
                final selected = _selectedStatus == filter.$1;
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedStatus = filter.$1);
                    context.read<CustomerOrderProvider>().fetchOrders(status: filter.$1);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.border,
                      ),
                    ),
                    child: Text(
                      filter.$2,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody(CustomerOrderProvider provider) {
    if (provider.loading && provider.orders.isEmpty) {
      return const LoadingState(message: 'Memuat pesanan...');
    }

    if (provider.error != null && provider.orders.isEmpty) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Gagal memuat pesanan',
        subtitle: provider.error,
        actionLabel: 'Coba Lagi',
        onAction: _load,
      );
    }

    if (provider.orders.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_rounded,
        title: 'Belum ada pesanan',
        subtitle: _selectedStatus == null
            ? 'Pesanan yang Anda buat akan tampil di sini.'
            : 'Tidak ada pesanan dengan status ini.',
        actionLabel: _selectedStatus != null ? 'Tampilkan Semua' : null,
        onAction: _selectedStatus != null
            ? () {
                setState(() => _selectedStatus = null);
                context.read<CustomerOrderProvider>().fetchOrders();
              }
            : null,
      );
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: provider.orders.length + (provider.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= provider.orders.length) {
          // load-more footer
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: provider.loadingMore
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : OutlinedButton.icon(
                      onPressed: () => context.read<CustomerOrderProvider>().loadMore(),
                      icon: const Icon(Icons.expand_more_rounded),
                      label: const Text('Muat lagi'),
                    ),
            ),
          );
        }
        final order = provider.orders[index];
        return OrderCard(
          order: order,
          index: index,
          onTap: () => _openOrder(order),
        );
      },
    );
  }
}
