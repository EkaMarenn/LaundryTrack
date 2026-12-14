import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/models/order.dart';
import '../../data/providers/admin_provider.dart';
import '../../data/providers/service_provider.dart';
import '../../utils/csv_download.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/order_card.dart';
import '../../widgets/snackbar.dart';
import 'admin_create_order_screen.dart';
import 'admin_order_detail_screen.dart';

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String? _status;
  String? _dateFrom;
  String? _dateTo;
  String _paymentStatus = '__all__'; // __all__ | unpaid | paid_pending | verified
  int? _serviceId;
  int _exportYear = 0;
  String _search = '';
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      // load services for filter dropdown (from DB via API)
      final sp = context.read<ServiceProvider>();
      if (sp.services.isEmpty) sp.fetchAll();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _load() {
    context.read<AdminProvider>().fetchOrders(
      status: _status,
      search: _search,
      dateFrom: _dateFrom,
      dateTo: _dateTo,
      paymentStatus: _paymentStatus == '__all__' ? null : _paymentStatus,
      serviceId: _serviceId,
    );
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() => _search = value.trim());
      _load();
    });
  }

  void _refresh() {
    _load();
    showAppSnackBar(context, message: 'Daftar pesanan disegarkan.');
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _search = '');
    _load();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _status = null;
      _search = '';
      _dateFrom = null;
      _dateTo = null;
      _paymentStatus = '__all__';
      _serviceId = null;
    });
    _load();
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AdminCreateOrderScreen()),
    );
    if (!mounted) return;
    if (created == true) _load();
  }

  void _openDetail(Order order) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AdminOrderDetailScreen(orderId: order.id)))
        .then((_) => _load());
  }

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);
    try {
      // Export is year-based only: either a specific year or all years.
      final yearParam = _exportYear == 0 ? null : _exportYear;
      final bytes = await context.read<AdminProvider>().exportOrdersCsv(
        year: yearParam,
      );
      final content = utf8.decode(bytes, allowMalformed: true);
      final suffix = yearParam == null ? 'semua-tahun' : '$yearParam';
      final filename = 'pesanan-umbahno-$suffix.csv';
      await downloadCsv(filename, content);
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, message: 'Gagal mengekspor CSV.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: (_dateFrom != null && _dateTo != null)
          ? DateTimeRange(
              start: DateTime.tryParse(_dateFrom!) ?? now,
              end: DateTime.tryParse(_dateTo!) ?? now,
            )
          : null,
      helpText: 'Pilih tanggal atau rentang tanggal',
      saveText: 'Terapkan',
    );
    if (picked != null && mounted) {
      setState(() {
        _dateFrom = _formatIsoDate(picked.start);
        _dateTo = _formatIsoDate(picked.end);
      });
      _load();
    }
  }

  String _formatIsoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _formatDisplayDate(String iso) {
    final parts = iso.split('-');
    if (parts.length == 3) return '${parts[2]}/${parts[1]}/${parts[0]}';
    return iso;
  }

  String get _dateFilterLabel {
    if (_dateFrom == null && _dateTo == null) return 'Tanggal';
    final from = _dateFrom != null ? _formatDisplayDate(_dateFrom!) : null;
    final to = _dateTo != null ? _formatDisplayDate(_dateTo!) : null;
    if (from != null && to != null) {
      return from == to ? from : '$from s.d. $to';
    }
    return from ?? to ?? 'Tanggal';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Kelola Pesanan'),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan Daftar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Buat Pesanan'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              onSubmitted: (value) {
                setState(() => _search = value.trim());
                _load();
              },
              decoration: InputDecoration(
                hintText: 'Cari nomor pesanan / pelanggan',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                for (int index = 0; index < _statusFilters.length; index++) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Builder(builder: (context) {
                    final (value, label) = _statusFilters[index];
                    final selected = _status == value;
                    return ChoiceChip(
                      showCheckmark: false,
                      label: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.visible),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _status = value);
                        _load();
                      },
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.standard,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : AppColors.textSecondary,
                      ),
                      selectedColor: AppColors.primary,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    );
                  }),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  _compactDateButton(),
                  _compactServiceButton(),
                  _compactPaymentButton(),
                  _compactExportButton(provider),
                ],
              ),
            ),
          ),
          if (_dateFrom != null || _dateTo != null || _paymentStatus != '__all__' || _serviceId != null || _search.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  runAlignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (_search.isNotEmpty)
                      _activeFilterChip(
                        label: 'Cari: $_search',
                        onDeleted: () {
                          _searchController.clear();
                          setState(() => _search = '');
                          _load();
                        },
                      ),
                    if (_dateFrom != null || _dateTo != null)
                      _activeFilterChip(
                        label: _dateFilterLabel,
                        onDeleted: () {
                          setState(() { _dateFrom = null; _dateTo = null; });
                          _load();
                        },
                      ),
                    if (_serviceId != null)
                      Builder(builder: (context) {
                        final services = context.watch<ServiceProvider>().services;
                        final name = services.where((s) => s.id == _serviceId).map((s) => s.name).firstOrNull ?? 'Layanan';
                        return _activeFilterChip(
                          label: name,
                          onDeleted: () {
                            setState(() => _serviceId = null);
                            _load();
                          },
                        );
                      }),
                    if (_paymentStatus != '__all__')
                      _activeFilterChip(
                        label: _paymentStatusLabel(_paymentStatus),
                        onDeleted: () {
                          setState(() => _paymentStatus = '__all__');
                          _load();
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.close_rounded, size: 14, color: AppColors.textSecondary),
                      label: const Text('Hapus Filter'),
                      onPressed: _clearFilters,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border, width: 1),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => _load(),
              child: _buildBody(provider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactDateButton() {
    final active = _dateFrom != null || _dateTo != null;
    final label = _dateFilterLabel;
    return Tooltip(
      message: 'Filter Tanggal',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _pickDateRange,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: active ? AppColors.primary : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: active ? AppColors.primary : AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_rounded, size: 14, color: active ? Colors.white : AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _paymentStatusLabel(String v) {
    switch (v) {
      case 'unpaid':
        return 'Belum Dibayar';
      case 'paid_pending':
        return 'Menunggu Verifikasi';
      case 'verified':
        return 'Lunas';
      default:
        return 'Status Pembayaran';
    }
  }

  Widget _compactPaymentButton() {
    final active = _paymentStatus != '__all__';
    final label = _paymentStatus == '__all__' ? 'Status Pembayaran' : _paymentStatusLabel(_paymentStatus);
    return PopupMenuButton<String>(
      tooltip: 'Filter Status Pembayaran',
      onSelected: (value) {
        setState(() => _paymentStatus = value);
        _load();
      },
      itemBuilder: (_) => const [
        PopupMenuItem<String>(value: '__all__', child: Text('Semua Status Pembayaran')),
        PopupMenuItem<String>(value: 'unpaid', child: Text('Belum Dibayar')),
        PopupMenuItem<String>(value: 'paid_pending', child: Text('Menunggu Verifikasi')),
        PopupMenuItem<String>(value: 'verified', child: Text('Lunas')),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? AppColors.primary : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.payments_rounded, size: 14, color: active ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.textSecondary),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 16, color: active ? Colors.white : AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _compactServiceButton() {
    final services = context.watch<ServiceProvider>().services.where((s) => s.isAvailable).toList();
    final active = _serviceId != null;
    String label = 'Layanan';
    if (active) {
      final match = services.where((s) => s.id == _serviceId).toList();
      label = match.isNotEmpty ? match.first.name : 'Layanan';
    }
    return PopupMenuButton<int>(
      tooltip: 'Filter Layanan',
      onSelected: (value) {
        setState(() => _serviceId = value == 0 ? null : value);
        _load();
      },
      itemBuilder: (_) => [
        const PopupMenuItem<int>(value: 0, child: Text('Semua Layanan')),
        ...services.map((s) => PopupMenuItem<int>(value: s.id, child: Text(s.name))),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? AppColors.primary : AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_laundry_service_rounded, size: 14, color: active ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? Colors.white : AppColors.textSecondary),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 16, color: active ? Colors.white : AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _activeFilterChip({required String label, required VoidCallback onDeleted}) {
    return InputChip(
      label: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.visible),
      onDeleted: onDeleted,
      deleteIcon: const Icon(Icons.close_rounded, size: 15),
      deleteIconColor: AppColors.textSecondary,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
      labelPadding: const EdgeInsets.only(left: 4, right: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
      backgroundColor: const Color(0xFFF8FAFC),
      side: const BorderSide(color: AppColors.border, width: 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  Widget _compactExportButton(AdminProvider provider) {
    final years = provider.yearOptions.isNotEmpty
        ? provider.yearOptions
        : [DateTime.now().year];
    return PopupMenuButton<int>(
      tooltip: 'Ekspor CSV',
      enabled: !_exporting,
      onSelected: (v) {
        setState(() => _exportYear = v);
        _exportCsv();
      },
      itemBuilder: (_) => [
        const PopupMenuItem<int>(value: 0, child: Text('Semua Tahun')),
        ...years.map((y) => PopupMenuItem<int>(value: y, child: Text('$y'))),
      ],
      child: Container(
        height: 32,
        width: 32,
        decoration: BoxDecoration(
          color: _exporting ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _exporting ? AppColors.primary : AppColors.border),
        ),
        child: _exporting
            ? const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              )
            : const Icon(Icons.download_rounded, size: 16, color: AppColors.textSecondary),
      ),
    );
  }

  static const List<(String?, String)> _statusFilters = [
    (null, 'Semua'),
    ('order_received', 'Pesanan Diterima'),
    ('washing', 'Dicuci'),
    ('drying', 'Dijemur'),
    ('ironing', 'Disetrika'),
    ('ready_for_pickup', 'Siap Diambil'),
    ('completed', 'Selesai'),
  ];

  Widget _buildBody(AdminProvider provider) {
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
        subtitle: _anyFilter()
            ? 'Tidak ada pesanan sesuai filter yang dipilih.'
            : 'Pesanan yang dibuat akan tampil di sini.',
        actionLabel: _anyFilter() ? 'Hapus Filter' : null,
        onAction: _clearFilters,
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: provider.orders.length,
      itemBuilder: (context, index) => OrderCard(
        order: provider.orders[index],
        showCustomer: true,
        onTap: () => _openDetail(provider.orders[index]),
      ),
    );
  }

  bool _anyFilter() => _status != null || _search.isNotEmpty || _dateFrom != null || _dateTo != null || _paymentStatus != '__all__' || _serviceId != null;
}

