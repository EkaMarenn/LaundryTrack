import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/service.dart';
import '../../data/providers/service_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/snackbar.dart';

class AdminServicesScreen extends StatefulWidget {
  const AdminServicesScreen({super.key});

  @override
  State<AdminServicesScreen> createState() => _AdminServicesScreenState();
}

class _AdminServicesScreenState extends State<AdminServicesScreen> {
  Future<void> _load() => context.read<ServiceProvider>().fetchAll();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ServiceProvider>();
      if (provider.services.isEmpty) provider.fetchAll();
    });
  }

  Future<void> _openForm({Service? service}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ServiceFormSheet(service: service),
    );
    if (saved == true && mounted) {
      showAppSnackBar(
        context,
        message: service == null ? 'Layanan berhasil ditambahkan.' : 'Layanan berhasil diperbarui.',
      );
    }
  }

  Future<void> _delete(Service service) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Hapus layanan?',
      message:
          'Layanan "${service.name}" akan dihapus permanen. Layanan yang sudah dipakai pesanan tidak dapat dihapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final ok = await context.read<ServiceProvider>().deleteService(service.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Layanan berhasil dihapus.'
          : context.read<ServiceProvider>().error ?? 'Gagal menghapus layanan.',
    );
  }

  Future<void> _toggle(Service service) async {
    final ok = await context.read<ServiceProvider>().toggleService(service.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? (service.isAvailable ? 'Layanan dinonaktifkan.' : 'Layanan diaktifkan.')
          : context.read<ServiceProvider>().error ?? 'Gagal mengubah ketersediaan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServiceProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Kelola Layanan'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Layanan Baru'),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: _buildBody(provider),
      ),
    );
  }

  Widget _buildBody(ServiceProvider provider) {
    if (provider.loading && provider.services.isEmpty) {
      return const LoadingState(message: 'Memuat layanan...');
    }
    if (provider.error != null && provider.services.isEmpty) {
      return EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Gagal memuat layanan',
        subtitle: provider.error,
        actionLabel: 'Coba Lagi',
        onAction: _load,
      );
    }
    if (provider.services.isEmpty) {
      return EmptyState(
        icon: Icons.cleaning_services_rounded,
        title: 'Belum ada layanan',
        subtitle: 'Tambahkan layanan pertama Anda untuk mulai menerima pesanan.',
        actionLabel: 'Tambah Layanan',
        onAction: () => _openForm(),
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: provider.services.length,
      itemBuilder: (context, index) {
        final service = provider.services[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (service.isAvailable ? AppColors.primary : AppColors.textMuted)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.local_laundry_service_rounded,
                      color: service.isAvailable ? AppColors.primary : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(service.name,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        if (service.description != null && service.description!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              service.description!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              '${AppFormatters.formatCurrency(service.pricePerKg)}/kg',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(Icons.schedule, size: 13, color: AppColors.textMuted),
                            const SizedBox(width: 3),
                            Text(
                              '±${service.durationHours} jam',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: service.isAvailable,
                    onChanged: (_) => _toggle(service),
                    activeThumbColor: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (service.isAvailable ? AppColors.success : AppColors.warning)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      service.isAvailable ? 'Tersedia' : 'Nonaktif',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: service.isAvailable ? AppColors.success : AppColors.warning,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _openForm(service: service),
                    icon: const Icon(Icons.edit_rounded, size: 16),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: () => _delete(service),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.error),
                    label: const Text('Hapus', style: TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ServiceFormSheet extends StatefulWidget {
  const _ServiceFormSheet({this.service});

  final Service? service;

  @override
  State<_ServiceFormSheet> createState() => _ServiceFormSheetState();
}

class _ServiceFormSheetState extends State<_ServiceFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _durationController;
  late bool _isAvailable;
  bool _saving = false;

  bool get _editing => widget.service != null;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    _nameController = TextEditingController(text: service?.name ?? '');
    _descriptionController = TextEditingController(text: service?.description ?? '');
    _priceController = TextEditingController(
      text: service == null ? '' : service.pricePerKg.toStringAsFixed(0),
    );
    _durationController = TextEditingController(text: service?.durationHours.toString() ?? '24');
    _isAvailable = service?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    final price = double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0;
    final duration = int.tryParse(_durationController.text.trim()) ?? 0;
    final payload = {
      'name': _nameController.text.trim(),
      'description': _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      'price_per_kg': price,
      'duration_hours': duration,
      'is_available': _isAvailable,
    };

    final provider = context.read<ServiceProvider>();
    final ok = _editing
        ? await provider.updateService(widget.service!.id, payload)
        : await provider.createService(payload);

    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      showAppSnackBar(
        context,
        message: provider.error ?? 'Gagal menyimpan layanan.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    _editing ? 'Edit Layanan' : 'Layanan Baru',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AppTextField(
                controller: _nameController,
                label: 'Nama Layanan',
                icon: Icons.local_laundry_service_outlined,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama layanan wajib diisi.' : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _descriptionController,
                label: 'Deskripsi (opsional)',
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _priceController,
                label: 'Harga per kg (Rp)',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                prefixText: 'Rp ',
                validator: (v) {
                  final price = double.tryParse((v ?? '').replaceAll(',', '.'));
                  if (price == null || price < 0) return 'Harga tidak valid.';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _durationController,
                label: 'Estimasi Durasi (jam)',
                keyboardType: TextInputType.number,
                icon: Icons.schedule_outlined,
                validator: (v) {
                  final duration = int.tryParse((v ?? '').trim());
                  if (duration == null || duration < 1 || duration > 720) {
                    return 'Durasi harus 1 - 720 jam.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Layanan tersedia', style: TextStyle(fontSize: 14)),
                subtitle: const Text(
                  'Pelanggan hanya dapat memesan layanan yang tersedia.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                value: _isAvailable,
                activeThumbColor: AppColors.primary,
                onChanged: (value) => setState(() => _isAvailable = value),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(_editing ? 'Simpan Perubahan' : 'Tambah Layanan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

