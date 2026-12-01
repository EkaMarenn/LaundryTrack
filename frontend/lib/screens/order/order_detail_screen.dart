import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/order.dart';
import '../../data/models/order_detail.dart';
import '../../data/providers/order_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/timeline_view.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.embedded = false,
  });

  final int orderId;

  /// When embedded inside another scrollable context (e.g. tracking tab),
  /// the Scaffold/AppBar is omitted.
  final bool embedded;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Future<void> _load() => context.read<CustomerOrderProvider>().fetchTracking(widget.orderId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(OrderDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.orderId != oldWidget.orderId && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomerOrderProvider>();
    final tracking = provider.trackingFor(widget.orderId);
    final order = tracking?.order;

    final body = RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: _buildBody(provider, order, tracking),
    );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail & Tracking'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildBody(
    CustomerOrderProvider provider,
    Order? order,
    TrackingData? tracking,
  ) {
    if (provider.loading && order == null) {
      return const LoadingState(message: 'Memuat pesanan...');
    }

    if (provider.error != null && order == null) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Gagal memuat pesanan',
        subtitle: provider.error,
        actionLabel: 'Coba Lagi',
        onAction: _load,
      );
    }

    if (order == null) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Pesanan tidak ditemukan',
      );
    }

    final status = parseOrderStatus(order.status);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeaderCard(order: order, status: status),
          const SizedBox(height: 20),
          const Text(
            'Timeline Progres',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Status diperbarui langsung oleh pegawai laundry.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: tracking == null
                ? const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: LoadingState(message: 'Memuat timeline...'),
                  )
                : OrderTimeline(timeline: tracking.timeline),
          ),
          const SizedBox(height: 20),
          if (order.details.isNotEmpty) ...[
            const Text(
              'Rincian Item',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ...order.details.map(_detailRow),
          ],
          if (order.notes != null && order.notes!.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'Catatan Khusus',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
              ),
              child: Text(
                order.notes!,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _TotalCard(order: order),
          if (order.isReadyForPickup || order.paymentMethod != null || order.isPaid) ...[
            const SizedBox(height: 16),
            _PaymentSection(order: order),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primaryLight.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Simpan nomor pesanan ${order.orderNumber} untuk memudahkan pengecekan di outlet.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(OrderDetail detail) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.itemName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  '${AppFormatters.formatWeight(detail.weightKg)} • ${AppFormatters.formatCurrency(detail.pricePerKg)}/kg',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Text('x${detail.quantity}', style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(width: 12),
          Text(
            AppFormatters.formatCurrency(detail.subtotal),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.order, required this.status});

  final Order order;
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: status.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(status.icon, color: status.color, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.orderNumber,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    StatusChip(
                      label: order.statusLabel,
                      color: status.color,
                      icon: status.icon,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _meta(
                  icon: Icons.local_laundry_service_outlined,
                  label: 'Layanan',
                  value: order.serviceName,
                ),
              ),
              Expanded(
                child: _meta(
                  icon: Icons.balance_outlined,
                  label: 'Berat',
                  value: order.hasWeight
                      ? AppFormatters.formatWeight(order.weightKg)
                      : 'Belum ditimbang',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _meta(
                  icon: Icons.schedule_outlined,
                  label: 'Estimasi Selesai',
                  value: AppFormatters.formatDateTime(order.estimatedCompletionAt),
                ),
              ),
              Expanded(
                child: _meta(
                  icon: Icons.event_outlined,
                  label: 'Tanggal Pesanan',
                  value: AppFormatters.formatDate(order.createdAt),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _meta({required IconData icon, required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: AppColors.textMuted),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.receipt_long_rounded, color: Colors.white70),
          const SizedBox(width: 10),
          const Text(
            'Total Pembayaran',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const Spacer(),
          Text(
            order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentSection extends StatelessWidget {
  const _PaymentSection({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final isPaid = order.isPaid;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPaid ? AppColors.success.withValues(alpha: 0.4) : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.payments_rounded,
                color: isPaid ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Status Pembayaran',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              StatusChip(
                label: isPaid ? 'Sudah Dibayar' : 'Belum Dibayar',
                color: isPaid ? AppColors.success : AppColors.warning,
                icon: isPaid ? Icons.check_circle_rounded : Icons.hourglass_empty_rounded,
                small: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _paymentRow('Metode', order.paymentMethodLabel),
          _paymentRow('Total', order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-'),
          if (order.paidAt != null)
            _paymentRow('Dibayar Pada', AppFormatters.formatDateTime(order.paidAt)),
          const SizedBox(height: 8),
          if (!isPaid && order.paymentMethod == null && order.isReadyForPickup) ...[
            const Text(
              'Pilih metode pembayaran setelah pesanan siap diambil:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _setMethod(context, 'cash'),
                    icon: const Icon(Icons.payments_rounded, size: 18),
                    label: const Text('Cash'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _setMethod(context, 'transfer'),
                    icon: const Icon(Icons.account_balance_rounded, size: 18),
                    label: const Text('Transfer'),
                  ),
                ),
              ],
            ),
          ] else if (!isPaid && order.paymentMethod != null) ...[
            const Text(
              'Metode pembayaran sudah dipilih. Admin akan mengonfirmasi setelah uang diterima.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _setMethod(BuildContext context, String method) async {
    final ok = await context.read<CustomerOrderProvider>().setPaymentMethod(order.id, method);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Metode pembayaran berhasil disimpan.'
          : context.read<CustomerOrderProvider>().error ?? 'Gagal menyimpan metode pembayaran.',
    );
  }
}

