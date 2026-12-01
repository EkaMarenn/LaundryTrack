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
        if (canEdit) ...[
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
        if (canEdit)
          OutlinedButton.icon(
            onPressed: () => _openEditDialog(order),
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: const Text('Edit Info Pesanan'),
          ),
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
          _metaRow('Total', order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-'),
          _metaRow('Metode Pembayaran', order.isPaid ? order.paymentMethodLabel : (order.paymentMethod == null ? '-' : order.paymentMethodLabel)),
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
              const Icon(Icons.scale_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Berat Cucian',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              if (hasWeight)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Sudah Diisi',
                      style: TextStyle(fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasWeight
                ? 'Berat tercatat ${AppFormatters.formatWeight(order.weightKg)} • Total ${AppFormatters.formatCurrency(order.totalPrice ?? 0)}'
                : 'Berat cucian belum diinput. Gunakan aksi terpisah ini setelah pesanan diterima.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          if (!order.isCompleted) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => _openWeightDialog(order),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: Text(hasWeight ? 'Ubah Berat' : 'Input Berat Cucian'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentCard(Order order) {
    final isPaid = order.isPaid;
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
              Icon(Icons.payments_rounded, color: isPaid ? AppColors.success : AppColors.warning),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Pembayaran',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (isPaid ? AppColors.success : AppColors.warning).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isPaid ? 'Sudah Dibayar' : 'Belum Dibayar',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isPaid ? AppColors.success : AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _metaRow('Metode', order.paymentMethodLabel),
          _metaRow('Total', order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-'),
          if (order.paidAt != null) _metaRow('Dibayar Pada', AppFormatters.formatDateTime(order.paidAt)),
          if (!isPaid) ...[
            const SizedBox(height: 8),
            const Text(
              'Pendapatan baru masuk setelah admin mengonfirmasi pembayaran lunas.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: order.paymentMethod == null || !order.hasWeight
                  ? null
                  : () => _confirmMarkPaid(order),
              icon: const Icon(Icons.verified_rounded, size: 18),
              label: const Text('Konfirmasi Sudah Dibayar'),
            ),
            if (order.paymentMethod == null)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Pelanggan belum memilih metode pembayaran.',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Perbarui Status',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            forward.isEmpty
                ? 'Pesanan ini sudah selesai.'
                : 'Status hanya boleh maju ke tahap berikutnya sesuai alur laundry.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final stage in forward)
                OutlinedButton(
                  onPressed: () => _confirmUpdateStatus(order, stage),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    backgroundColor: stage == 'completed'
                        ? AppColors.success.withValues(alpha: 0.1)
                        : AppColors.primary.withValues(alpha: 0.06),
                    side: BorderSide(
                      color: stage == 'completed'
                          ? AppColors.success.withValues(alpha: 0.4)
                          : AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    OrderStages.labelOf(stage),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: stage == 'completed' ? AppColors.success : AppColors.primaryDark,
                    ),
                  ),
                ),
            ],
          ),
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
                  '${AppFormatters.formatWeight(detail.weightKg)} • ${AppFormatters.formatCurrency(detail.pricePerKg)}/kg',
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
      text: order.hasWeight ? order.weightKg.toStringAsFixed(order.weightKg % 1 == 0 ? 0 : 2) : '',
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
              'Berat diinput terpisah setelah pesanan dibuat. Total pembayaran akan dihitung otomatis.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: controller,
              label: 'Berat (kg)',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              hint: 'Contoh: 3.5',
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final weight = double.tryParse(controller.text.replaceAll(',', '.').trim());
    if (weight == null || weight < 0.5 || weight > 50) {
      showAppSnackBar(context, message: 'Berat harus antara 0.5 dan 50 kg.');
      return;
    }

    final ok = await context.read<AdminProvider>().inputWeight(order.id, weight);
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Berat cucian berhasil disimpan.'
          : context.read<AdminProvider>().error ?? 'Gagal menyimpan berat.',
    );
    if (ok) _load();
  }

  Future<void> _confirmMarkPaid(Order order) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Konfirmasi Pembayaran',
      message:
          'Tandai pesanan ${order.orderNumber} sebagai sudah dibayar (${order.paymentMethodLabel}) '
          'sebesar ${order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-'}?\n\n'
          'Pendapatan akan masuk ke laporan admin setelah dikonfirmasi.',
      confirmLabel: 'Ya, Sudah Dibayar',
    );
    if (!confirmed || !mounted) return;

    final ok = await context.read<AdminProvider>().updatePaymentStatus(order.id, 'paid');
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Pembayaran berhasil dikonfirmasi.'
          : context.read<AdminProvider>().error ?? 'Gagal mengonfirmasi pembayaran.',
    );
    if (ok) _load();
  }

  Future<void> _sendWhatsApp(Order order) async {
    final rawPhone = (order.user?.phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
    var phone = rawPhone.startsWith('+') ? rawPhone.substring(1) : rawPhone;
    if (phone.startsWith('0')) phone = '62${phone.substring(1)}';

    final total = order.totalPrice != null ? AppFormatters.formatCurrency(order.totalPrice!) : '-';
    final paymentLink = 'http://localhost:8000/pay/${order.id}';
    final message = 'Halo ${order.user?.name ?? "Pelanggan"},\n\n'
        'Pesanan laundry Anda dengan nomor *${order.orderNumber}* sudah *Siap Diambil*.\n\n'
        'Total pembayaran: *$total*\n'
        'Metode pembayaran: Cash / Transfer\n\n'
        'Silakan pilih metode pembayaran melalui tautan berikut:\n$paymentLink\n\n'
        'Terima kasih telah menggunakan LaundryTrack.';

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

