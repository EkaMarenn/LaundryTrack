import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../data/models/order.dart';
import '../../data/models/order_detail.dart';
import '../../data/models/order_status_history.dart';
import '../../data/providers/admin_provider.dart';
import '../../data/providers/service_provider.dart';
import '../../utils/formatters.dart';
import '../../utils/order_stages.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/status_chip.dart';

class AdminOrderDetailScreen extends StatefulWidget {
  const AdminOrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  State<AdminOrderDetailScreen> createState() => _AdminOrderDetailScreenState();
}

class _AdminOrderDetailScreenState extends State<AdminOrderDetailScreen> {
  void _load() => context.read<AdminProvider>().fetchOrderDetail(widget.orderId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
      final services = context.read<ServiceProvider>();
      if (services.services.isEmpty) services.fetchAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final order = provider.selectedOrder;
    final matching = order?.id == widget.orderId;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Detail Pesanan'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async => _load(),
        child: _buildBody(provider, order, matching),
      ),
    );
  }

  Widget _buildBody(AdminProvider provider, Order? order, bool matching) {
    if (provider.loading && !matching) {
      return const LoadingState(message: 'Memuat pesanan...');
    }
    if (!matching) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Pesanan tidak ditemukan',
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
    final canEdit = !order.isCompleted;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _headerCard(order, status),
        const SizedBox(height: 16),
        if (order.isReadyForPickup && !order.isPaid) ...[
          _whatsappCard(order),
          const SizedBox(height: 16),
        ],
        _weightCard(order),
        const SizedBox(height: 16),
        _paymentCard(order),
        const SizedBox(height: 16),
        if (!order.isCompleted) ...[
          _advanceCard(order),
          const SizedBox(height: 16),
        ],
        if (order.statusHistories.isNotEmpty) ...[
          _sectionTitle('Riwayat Status'),
          ...order.statusHistories.reversed.map(_historyTile),
          const SizedBox(height: 16),
        ],
        if (order.details.isNotEmpty) ...[
          _sectionTitle('Rincian Item'),
          ...order.details.map(_detailTile),
          const SizedBox(height: 16),
        ],
        if (order.notes != null && order.notes!.isNotEmpty) ...[
          _sectionTitle('Catatan'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
            ),
            child: Text(order.notes!, style: const TextStyle(fontSize: 13)),
          ),
          const SizedBox(height: 16),
        ],
        if (canEdit && order.status == 'order_received' && !order.isConfirmed) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openEditDialog(order),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Edit Info Pesanan'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _confirmOrder(order),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text('Konfirmasi Pesanan'),
                ),
              ),
            ],
          ),
        ] else if (canEdit && order.status == 'order_received' && order.isConfirmed) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: const Text('Pesanan sudah dikonfirmasi. Info pesanan tidak dapat diedit lagi.',
                style: TextStyle(fontSize: 12, color: AppColors.success)),
          ),
        ],
      ],
    );
  }

  Widget _headerCard(Order order, OrderStatus status) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: status.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(status.icon, color: status.color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.orderNumber,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    StatusChip(label: order.statusLabel, color: status.color, icon: status.icon, small: true),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          _metaRow('Pelanggan', order.user?.name ?? '-'),
          _metaRow('Kontak', order.user?.email ?? '-'),
          _metaRow('Telepon', order.user?.phone ?? '-'),
          _metaRow('Layanan', order.serviceName),
          _metaRow('Berat', order.hasWeight ? AppFormatters.formatWeight(order.weightKg) : 'Belum Diisi'),
          _metaRow('Total', (order.isWeightLocked && order.totalPrice != null) ? AppFormatters.formatCurrency(order.totalPrice!) : '-'),
          _metaRow('Metode Pembayaran', order.isReadyOrBeyond ? order.paymentMethodLabel : '-'),
          _metaRow('Status Pembayaran', order.paymentStatusLabel),
          _metaRow('Dibuat', AppFormatters.formatDateTime(order.createdAt)),
          _metaRow('Estimasi Selesai', AppFormatters.formatDateTime(order.estimatedCompletionAt)),
          _metaRow('Perubahan Terakhir', AppFormatters.formatDateTime(order.updatedAt)),
        ],
      ),
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _weightCard(Order order) {
    final hasWeight = order.hasWeight;
    final locked = order.isWeightLocked;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(locked ? Icons.lock_rounded : Icons.scale_rounded, color: locked ? AppColors.success : AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Berat Cucian',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (locked ? AppColors.success : AppColors.warning).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(locked ? 'Berat terkunci' : 'Belum diisi',
                    style: TextStyle(fontSize: 11, color: locked ? AppColors.success : AppColors.warning, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasWeight
                ? 'Berat tercatat ${AppFormatters.formatWeight(order.weightKg)} \u2022 Total ${AppFormatters.formatCurrency(order.totalPrice ?? 0)}'
                : 'Berat cucian belum diinput. Gunakan aksi terpisah ini setelah pesanan diterima.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          if (!locked && !order.isCompleted && order.isConfirmed) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => _openWeightDialog(order),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: Text(hasWeight ? 'Ubah Berat' : 'Input Berat Cucian'),
            ),
          ] else if (!order.isConfirmed && !order.isCompleted) ...[
            const SizedBox(height: 8),
            const Text('Konfirmasi pesanan terlebih dahulu sebelum mengisi berat.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ] else if (locked) ...[
            const SizedBox(height: 8),
            const Text('Berat tidak dapat diubah lagi setelah dikunci.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }

  Widget _paymentCard(Order order) {
    final isVerified = order.isVerified;
    final isPending = order.isPaymentPending;
    final Color statusColor = isVerified ? AppColors.success : (isPending ? const Color(0xFF2563EB) : AppColors.warning);
    final IconData statusIcon = isVerified ? Icons.verified_rounded : (isPending ? Icons.hourglass_top_rounded : Icons.payments_rounded);
    final bool canShowPayActions = order.isReadyOrBeyond;
    final String helper = !canShowPayActions
        ? 'Menunggu pesanan Siap Diambil.'
        : (isVerified
            ? 'Pembayaran terverifikasi dan sudah masuk pendapatan.'
            : (isPending
                ? 'Customer sudah membayar. Pendapatan masuk setelah Anda memverifikasi.'
                : 'Menunggu customer melakukan pembayaran.'));
    final bool canVerify = canShowPayActions && (isPending || (!isVerified && order.paymentMethod == 'cash'));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, color: statusColor),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text('Pembayaran',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isVerified ? 'Lunas' : (isPending ? 'Menunggu Verifikasi' : 'Belum Dibayar'),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _metaRow('Metode', canShowPayActions ? order.paymentMethodLabel : '-'),
          _metaRow('Total', (order.isWeightLocked && order.totalPrice != null) ? AppFormatters.formatCurrency(order.totalPrice!) : '-'),
          if (order.paidAt != null) _metaRow('Dibayar Pada', AppFormatters.formatDateTime(order.paidAt)),
          if (order.verifiedAt != null) _metaRow('Diverifikasi Pada', AppFormatters.formatDateTime(order.verifiedAt)),
          if (order.verifiedByName != null) _metaRow('Diverifikasi Oleh', order.verifiedByName!),
          const SizedBox(height: 8),
          Text(helper, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          if (canShowPayActions && !isVerified) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (!canVerify || order.paymentMethod == null || !order.isWeightLocked)
                    ? null
                    : () => _confirmMarkPaid(order),
                icon: const Icon(Icons.verified_rounded, size: 18),
                label: const Text('Verifikasi Pembayaran', maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
            if (order.paymentMethod == null)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Pelanggan belum memilih metode pembayaran.',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              ),
            if (order.paymentMethod != null && !isPending && order.paymentMethod != 'cash')
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Menunggu customer menekan "Saya Sudah Bayar" terlebih dahulu.',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              ),
          ],
        ],
      ),
    );
  }
  Widget _whatsappCard(Order order) {
    final phone = order.user?.phone ?? '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.chat_rounded, color: Color(0xFF059669)),
              SizedBox(width: 8),
              Expanded(
                child: Text('Notifikasi WhatsApp',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Pesanan siap diambil. Kirim pesan WhatsApp berisi total pembayaran dan link pemilihan metode pembayaran (Cash/Transfer).',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: phone.trim().isEmpty ? null : () => _sendWhatsApp(order),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Kirim WhatsApp'),
          ),
          if (phone.trim().isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Nomor telepon pelanggan tidak tersedia.',
                style: TextStyle(fontSize: 11, color: AppColors.error),
              ),
            ),
        ],
      ),
    );
  }
  /// Primary action: choose a forward-only status with optional notes.
  Widget _advanceCard(Order order) {
    final forward = OrderStages.forwardFrom(order.status);
    final isReceived = order.status == 'order_received';
    final blockedByConfirm = !order.isConfirmed;
    final blockedByWeight = !order.isWeightLocked;
    final blocked = blockedByConfirm || blockedByWeight;
    final inconsistent = !isReceived && blocked; // data tidak konsisten (seharusnya sudah dibackfill)

    String guidance;
    if (order.isCompleted) {
      guidance = 'Pesanan ini sudah selesai.';
    } else if (isReceived && blocked) {
      guidance = 'Konfirmasi pesanan dan isi berat terlebih dahulu sebelum memperbarui status.';
    } else if (inconsistent) {
      guidance = 'Data pesanan belum konsisten (konfirmasi/berat terkunci belum tercatat). Jalankan backfill/migrasi data, lalu muat ulang.';
    } else {
      guidance = 'Status hanya boleh maju ke tahap berikutnya sesuai alur laundry.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: inconsistent ? AppColors.error.withValues(alpha: 0.4) : AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Perbarui Status',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            guidance,
            style: TextStyle(fontSize: 12, color: inconsistent ? AppColors.error : AppColors.textSecondary),
          ),
          if (inconsistent) ...[
            const SizedBox(height: 8),
            Text(
              'Status: ${order.statusLabel} • Konfirmasi: ${order.isConfirmed ? "ada" : "belum"} • Berat terkunci: ${order.isWeightLocked ? "ya" : "belum"}',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final stage in forward)
                Builder(builder: (context) {
                  final isCompleteStage = stage == 'completed';
                  final needsVerified = isCompleteStage && !order.isVerified;
                  final disabled = blocked || needsVerified;
                  final label = stage == 'ready_for_pickup'
                      ? 'Siap Diambil'
                      : (stage == 'washing'
                          ? 'Dicuci'
                          : (stage == 'drying'
                              ? 'Dijemur'
                              : (stage == 'ironing' ? 'Disetrika' : 'Selesai')));
                  return OutlinedButton(
                    onPressed: disabled ? null : () => _confirmUpdateStatus(order, stage),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: BorderSide(color: disabled ? AppColors.border : AppColors.primary),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  );
                }),
              if (forward.isEmpty)
                const Text('-', style: TextStyle(color: AppColors.textMuted)),
            ],
          ),
          if (forward.contains('completed') && !order.isVerified && !blocked) ...[
            const SizedBox(height: 8),
            Text(
              order.isPaymentPending
                  ? 'Customer sudah membayar. Verifikasi pembayaran terlebih dahulu sebelum menyelesaikan pesanan.'
                  : 'Selesai dapat dipilih setelah pembayaran diverifikasi. Menunggu customer membayar.',
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
    );
  }

  Widget _historyTile(OrderStatusHistory history) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.history_rounded, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        history.statusLabel,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      AppFormatters.formatDateTime(history.createdAt),
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
                if (history.notes != null && history.notes!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(history.notes!,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                if (history.changedBy != null && history.changedBy!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('Oleh: ${history.changedBy}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailTile(OrderDetail detail) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.itemName,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Text(
                  '${AppFormatters.formatWeight(detail.weightKg)} \u2022 ${AppFormatters.formatCurrency(detail.pricePerKg)}/kg',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Text('x${detail.quantity}', style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(width: 12),
          Text(AppFormatters.formatCurrency(detail.subtotal),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Future<void> _openWeightDialog(Order order) async {
    final controller = TextEditingController(
      text: order.hasWeight ? order.weightKg.toStringAsFixed(0) : '',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Input Berat Cucian', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Berat diinput terpisah setelah pesanan dibuat. Total dihitung otomatis (berat x harga layanan).',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: controller,
              label: 'Berat (kg)',
              keyboardType: TextInputType.number,
              hint: 'Contoh: 3',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lanjut')),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final weight = double.tryParse(controller.text.replaceAll(',', '.').trim());
    if (weight == null || weight < 1 || weight > 50 || weight % 1 != 0) {
      showAppSnackBar(context, message: 'Berat harus bilangan bulat antara 1 dan 50 kg.');
      return;
    }
    final total = weight * (order.service?.pricePerKg ?? 0);

    final step1 = await ConfirmDialog.show(
      context,
      title: 'Konfirmasi Berat',
      message: 'Berat: ${AppFormatters.formatWeight(weight)}\nTotal: ${AppFormatters.formatCurrency(total)}',
      confirmLabel: 'Lanjut',
      cancelLabel: 'Batal',
    );
    if (!step1 || !mounted) return;

    final step2 = await ConfirmDialog.show(
      context,
      title: 'Kunci Berat',
      message: 'Berat tidak dapat diubah lagi setelah dikonfirmasi. Yakin berat ${AppFormatters.formatWeight(weight)} sudah benar?',
      confirmLabel: 'Ya, Kunci Berat',
      cancelLabel: 'Periksa Lagi',
    );
    if (!step2 || !mounted) return;

    final ok = await context.read<AdminProvider>().inputWeight(order.id, weight);
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Berat cucian berhasil dikunci.'
          : context.read<AdminProvider>().error ?? 'Gagal menyimpan berat.',
    );
    if (ok) _load();
  }

  Future<void> _confirmOrder(Order order) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Konfirmasi Pesanan',
      message: 'Layanan: ${order.serviceName}.\n\nSetelah dikonfirmasi, info pesanan tidak dapat diedit lagi.',
      confirmLabel: 'Ya, Konfirmasi',
      cancelLabel: 'Periksa Lagi',
    );
    if (!confirmed || !mounted) return;
    final ok = await context.read<AdminProvider>().confirmOrder(order.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Pesanan berhasil dikonfirmasi.'
          : context.read<AdminProvider>().error ?? 'Gagal mengonfirmasi pesanan.',
    );
    if (ok) _load();
  }

  Future<void> _confirmMarkPaid(Order order) async {
    final step1 = await ConfirmDialog.show(
      context,
      title: 'Konfirmasi Pembayaran',
      message:
          'Ringkasan verifikasi:\n'
          'Metode: ${order.paymentMethodLabel}\n'
          'Total: ${order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-'}',
      confirmLabel: 'Lanjut',
      cancelLabel: 'Batal',
    );
    if (!step1 || !mounted) return;

    final step2 = await ConfirmDialog.show(
      context,
      title: 'Verifikasi Final',
      message:
          'Pastikan dana sudah benar-benar diterima. '
          'Pembayaran yang sudah diverifikasi tidak dapat dibatalkan. Verifikasi sekarang?',
      confirmLabel: 'Ya, Verifikasi',
      cancelLabel: 'Periksa Lagi',
    );
    if (!step2 || !mounted) return;

    final ok = await context.read<AdminProvider>().updatePaymentStatus(order.id, 'verified');
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Pembayaran berhasil diverifikasi.'
          : context.read<AdminProvider>().error ?? 'Gagal memverifikasi pembayaran.',
    );
    if (ok) _load();
  }

  Future<void> _sendWhatsApp(Order order) async {
    final rawPhone = (order.user?.phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
    var phone = rawPhone.startsWith('+') ? rawPhone.substring(1) : rawPhone;
    if (phone.startsWith('0')) phone = '62${phone.substring(1)}';

    final total = order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-';
    final link = await context.read<AdminProvider>().createPaymentLink(order.id);
    if (!mounted) return;
    if (link == null || link.isEmpty) {
      showAppSnackBar(context, message: context.read<AdminProvider>().error ?? 'Gagal membuat link pembayaran.');
      return;
    }

    final message = 'Halo ${order.user?.name ?? "Pelanggan"},\n'
        'Pesanan laundry Anda dengan nomor *${order.orderNumber}* sudah *Siap Diambil*.\n'
        'Total pembayaran: *$total*\n'
        'Metode pembayaran: Cash / Transfer\n'
        'Silakan pilih metode pembayaran melalui tautan berikut:\n'
        '$link\n'
        'Terima kasih telah menggunakan Umbahno.';

    final uri = Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      showAppSnackBar(context, message: 'Gagal membuka WhatsApp.');
    }
  }

  Future<void> _confirmUpdateStatus(Order order, String stage) async {
    final controller = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.update_rounded, size: 20, color: AppColors.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ubah ke "${OrderStages.labelOf(stage)}"?',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Perubahan ini akan tercatat pada riwayat status pesanan.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: controller,
              label: 'Catatan (opsional)',
              hint: 'Contoh: cucian sudah kering semua',
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Perbarui'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final ok = await context.read<AdminProvider>().updateStatus(
          order.id,
          stage,
          notes: controller.text.trim(),
        );

    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, message: 'Status diperbarui ke ${OrderStages.labelOf(stage)}.');
      _load();
    } else {
      showAppSnackBar(
        context,
        message: context.read<AdminProvider>().error ?? 'Gagal memperbarui status.',
      );
    }
  }

  Future<void> _openEditDialog(Order order) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _EditOrderDialog(order: order),
    );
    if (payload == null || !mounted) return;

    final ok = await context.read<AdminProvider>().updateOrder(order.id, payload);
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, message: 'Pesanan berhasil diperbarui.');
      _load();
    } else {
      showAppSnackBar(
        context,
        message: context.read<AdminProvider>().error ?? 'Gagal memperbarui pesanan.',
      );
    }
  }
}

class _EditOrderDialog extends StatefulWidget {
  const _EditOrderDialog({required this.order});

  final Order order;

  @override
  State<_EditOrderDialog> createState() => _EditOrderDialogState();
}

class _EditOrderDialogState extends State<_EditOrderDialog> {
  late final TextEditingController _notesController;
  int? _serviceId;
  DateTime? _estimatedAt;

  @override
  void initState() {
    super.initState();
    final order = widget.order;
    _notesController = TextEditingController(text: order.notes ?? '');
    _serviceId = order.service?.id;
    _estimatedAt = order.estimatedCompletionAt;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickEstimate() async {
    final initial = _estimatedAt ?? DateTime.now().add(const Duration(hours: 24));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    setState(() => _estimatedAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  void _submit() {
    if (_serviceId == null) {
      showAppSnackBar(context, message: 'Silakan pilih layanan.');
      return;
    }
    Navigator.of(context).pop({
      'service_id': _serviceId,
      'notes': _notesController.text.trim(),
      if (_estimatedAt != null) 'estimated_completion_at': _estimatedAt!.toUtc().toIso8601String(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = context.watch<ServiceProvider>().services;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Edit Pesanan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _serviceId,
              decoration: const InputDecoration(labelText: 'Layanan'),
              items: services
                  .map((service) => DropdownMenuItem(
                        value: service.id,
                        child: Text(service.name, style: const TextStyle(fontSize: 14)),
                      ))
                  .toList(),
              onChanged: (value) => setState(() => _serviceId = value),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickEstimate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Estimasi Selesai'),
                child: Row(
                  children: [
                    const Icon(Icons.event_outlined, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppFormatters.formatDateTime(_estimatedAt),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _notesController,
              label: 'Catatan',
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}


