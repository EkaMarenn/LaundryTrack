import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/service.dart';
import '../../data/providers/admin_provider.dart';
import '../../data/providers/service_provider.dart';
import '../../data/repositories/admin_repository.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/snackbar.dart';

/// Admin creates an order on behalf of a customer.
/// Berat cucian diinput terpisah lewat aksi "Input Berat" setelah pesanan dibuat.
class AdminCreateOrderScreen extends StatefulWidget {
  const AdminCreateOrderScreen({super.key, this.initialCustomerId});

  final int? initialCustomerId;

  @override
  State<AdminCreateOrderScreen> createState() => _AdminCreateOrderScreenState();
}

class _AdminCreateOrderScreenState extends State<AdminCreateOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _weightController = TextEditingController();

  Service? _selectedService;
  CustomerSummary? _selectedCustomer;
  DateTime? _estimatedAt;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ServiceProvider>().fetchAll();
      final admin = context.read<AdminProvider>();
      admin.fetchCustomers().then((_) {
        if (!mounted || widget.initialCustomerId == null) return;
        try {
          setState(() {
            _selectedCustomer = admin.customers.firstWhere(
              (c) => c.id == widget.initialCustomerId,
            );
          });
        } catch (_) {
          // Customer not in the first page; ignore.
        }
      });
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  DateTime? get _autoEstimate => _selectedService == null
      ? null
      : DateTime.now().add(Duration(hours: _selectedService!.durationHours));

  Future<void> _pickCustomer() async {
    final picked = await showModalBottomSheet<CustomerSummary>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _CustomerPickerSheet(),
    );
    if (picked != null && mounted) setState(() => _selectedCustomer = picked);
  }

  Future<void> _pickEstimate() async {
    final initial = _estimatedAt ?? _autoEstimate ?? DateTime.now().add(const Duration(hours: 24));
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

  Future<void> _submit() async {
    if (_selectedCustomer == null) {
      showAppSnackBar(context, message: 'Silakan pilih pelanggan terlebih dahulu.');
      return;
    }
    if (_selectedService == null) {
      showAppSnackBar(context, message: 'Silakan pilih jenis layanan terlebih dahulu.');
      return;
    }
    if (_weightController.text.trim().isEmpty) {
      showAppSnackBar(context, message: 'Berat cucian wajib diisi.');
      return;
    }
    final weight = double.tryParse(_weightController.text.trim().replaceAll(',', '.'));
    if (weight == null || weight <= 0) {
      showAppSnackBar(context, message: 'Berat cucian tidak valid.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);

    final order = await context.read<AdminProvider>().createOrder(
          userId: _selectedCustomer!.id,
          serviceId: _selectedService!.id,
          weightKg: weight,
          notes: _notesController.text.trim(),
          estimatedCompletionAt: _estimatedAt,
        );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (order == null) {
      showAppSnackBar(
        context,
        message: context.read<AdminProvider>().error ?? 'Gagal membuat pesanan.',
      );
      return;
    }

    showAppSnackBar(context, message: 'Pesanan ${order.orderNumber} berhasil dibuat.');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final services = context.watch<ServiceProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Buat Pesanan Pelanggan')),
      body: services.loading && services.services.isEmpty
          ? const LoadingState(message: 'Memuat layanan...')
          : services.error != null && services.services.isEmpty
              ? EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Gagal memuat layanan',
                  subtitle: services.error,
                  actionLabel: 'Coba Lagi',
                  onAction: () => context.read<ServiceProvider>().fetchAll(),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      _customerCard(),
                      const SizedBox(height: 20),
                      _sectionTitle('1', 'Pilih Layanan'),
                      const SizedBox(height: 10),
                      ...services.services.map(_serviceCard),
                      const SizedBox(height: 24),
                      _sectionTitle('2', 'Estimasi & Catatan'),
                      const SizedBox(height: 10),
                      _estimateCard(),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: _weightController,
                        label: 'Berat Cucian (kg)',
                        hint: 'Contoh: 2.5',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Berat wajib diisi.';
                          final w = double.tryParse(v.trim().replaceAll(',', '.'));
                          if (w == null || w <= 0) return 'Berat tidak valid.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: _notesController,
                        label: 'Catatan (opsional)',
                        hint: 'Contoh: pisahkan pakaian putih',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 20),
                      _summaryCard(),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Text('Simpan Pesanan'),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _customerCard() {
    final customer = _selectedCustomer;
    return InkWell(
      onTap: _pickCustomer,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                customer == null ? Icons.person_search_rounded : Icons.person_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer?.name ?? 'Pilih Pelanggan',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    customer == null
                        ? 'Ketuk untuk memilih pelanggan'
                        : '${customer.email} • ${customer.phone ?? '-'}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String step, String title) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          child: Center(
            child: Text(
              step,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _serviceCard(Service service) {
    final selected = _selectedService?.id == service.id;
    return GestureDetector(
      onTap: () => setState(() => _selectedService = service),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.06) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary.withValues(alpha: 0.14) : AppColors.surfaceHover,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.local_laundry_service_rounded,
                color: selected ? AppColors.primary : AppColors.textMuted,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          service.name,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (!service.isAvailable)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Nonaktif',
                            style: TextStyle(fontSize: 10, color: AppColors.error),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '${AppFormatters.formatCurrency(service.pricePerKg)}/kg',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(Icons.schedule, size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 3),
                      Text(
                        '±${service.durationHours} jam',
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.border,
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _estimateCard() {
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
              const Icon(Icons.schedule_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _estimatedAt != null
                      ? 'Estimasi manual: ${AppFormatters.formatDateTime(_estimatedAt)}'
                      : 'Estimasi otomatis: ${_selectedService != null ? AppFormatters.formatDateTime(_autoEstimate) : '-'}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickEstimate,
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: const Text('Atur Manual'),
                ),
              ),
              if (_estimatedAt != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Hapus estimasi manual',
                  onPressed: () => setState(() => _estimatedAt = null),
                  icon: const Icon(Icons.close_rounded, color: AppColors.error),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  double get _estimatedTotal {
    final weight = double.tryParse(_weightController.text.trim().replaceAll(',', '.')) ?? 0;
    final price = _selectedService?.pricePerKg ?? 0;
    return weight * price;
  }

  Widget _summaryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E40AF), Color(0xFF2563EB)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Pesanan',
            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _summaryRow('Pelanggan', _selectedCustomer?.name ?? 'Belum dipilih'),
          _summaryRow('Layanan', _selectedService?.name ?? 'Belum dipilih'),
          _summaryRow('Berat', _weightController.text.isEmpty ? 'Belum diisi' : '${_weightController.text} kg'),
          _summaryRow('Estimasi selesai', AppFormatters.formatDateTime(_estimatedAt ?? _autoEstimate)),
          const SizedBox(height: 6),
          const Divider(color: Colors.white24, height: 1),
          Row(
            children: [
              const Text('Total Estimasi', style: TextStyle(color: Colors.white70, fontSize: 13)),
              const Spacer(),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _weightController,
                builder: (context, value, child) => Text(
                  AppFormatters.formatCurrency(_estimatedTotal),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Searchable customer picker used by the admin create-order form.
class _CustomerPickerSheet extends StatefulWidget {
  const _CustomerPickerSheet();

  @override
  State<_CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<_CustomerPickerSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AdminProvider>().fetchCustomers();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) context.read<AdminProvider>().fetchCustomers(search: value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Pilih Pelanggan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: const InputDecoration(
              hintText: 'Cari nama / email / telepon',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          if (admin.loading && admin.customers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (admin.customers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Tidak ada pelanggan ditemukan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.55),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: admin.customers.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final customer = admin.customers[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                      child: Text(
                        _initials(customer.name),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    title: Text(customer.name,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${customer.email} • ${customer.phone ?? '-'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: Text(
                      '${customer.ordersCount} pesanan',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    onTap: () => Navigator.of(context).pop(customer),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}