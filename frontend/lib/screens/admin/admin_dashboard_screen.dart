import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/providers/admin_provider.dart';
import '../../data/providers/auth_provider.dart';
import '../../utils/csv_download.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/order_card.dart';
import '../../widgets/snackbar.dart';
import '../../widgets/stat_card.dart';
import 'admin_order_detail_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> with WidgetsBindingObserver {
  bool _exporting = false;
  int _exportYear = 0;
  bool _chartLoading = false;
  int _filterYear = DateTime.now().year;
  int _filterMonth = DateTime.now().month;
  int? _weekInMonth = (((DateTime.now().day - 1) ~/ 7) + 1).clamp(1, 4).toInt();
  Timer? _pollTimer;
  int _lastRevision = -1;
  AdminProvider? _adminRef;

  Future<void> _load() => context.read<AdminProvider>().fetchDashboard();

  Future<void> _refresh() async {
    await _load();
    await _applyChartFilter(silent: true);
    if (!mounted) return;
    showAppSnackBar(context, message: 'Data berhasil direfresh.');
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!mounted) return;
      // silent refresh (stale-while-revalidate): no full-screen loading
      _silentReload();
    });
  }

  Future<void> _silentReload() async {
    if (!mounted) return;
    try {
      await context.read<AdminProvider>().fetchDashboard();
      if (!mounted) return;
      await _applyChartFilter(silent: true);
    } catch (_) {
      // keep stale data on screen
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
      _applyChartFilter(silent: true);
      _adminRef = context.read<AdminProvider>();
      _lastRevision = _adminRef!.dashboardRevision;
      _adminRef!.addListener(_onProviderChanged);
      _startPolling();
    });
  }

  void _onProviderChanged() {
    if (!mounted || _adminRef == null) return;
    final rev = _adminRef!.dashboardRevision;
    if (rev != _lastRevision) {
      _lastRevision = rev;
      _silentReload();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _silentReload();
      _startPolling();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      _pollTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _adminRef?.removeListener(_onProviderChanged);
    super.dispose();
  }

  Future<void> _exportYearly() async {
    setState(() => _exporting = true);
    try {
      final bytes = await context.read<AdminProvider>().exportYearlyRevenueCsv(_exportYear);
      if (!mounted) return;
      final content = utf8.decode(bytes);
      final filename = _exportYear == 0 ? 'pendapatan-tahunan-semua-tahun.csv' : 'pendapatan-tahunan-$_exportYear.csv';
      await downloadCsv(filename, content);
      if (!mounted) return;
      final label = _exportYear == 0 ? 'semua tahun' : '$_exportYear';
      showAppSnackBar(context, message: 'Laporan pendapatan $label berhasil diekspor.');
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context,
          message: context.read<AdminProvider>().error ?? 'Gagal mengekspor laporan.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _compactExportButton(AdminProvider admin) {
    final years = admin.yearOptions;
    return PopupMenuButton<int>(
      tooltip: 'Ekspor Pendapatan Tahunan',
      enabled: !_exporting,
      onSelected: (v) {
        setState(() => _exportYear = v);
        _exportYearly();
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

  Future<void> _applyChartFilter({bool silent = false}) async {
    if (mounted) setState(() => _chartLoading = true);
    try {
      final res = await context.read<AdminProvider>().fetchChartRevenue(
            year: _filterYear == 0 ? null : _filterYear,
            month: _filterMonth == 0 ? null : _filterMonth,
            weekInMonth: _weekInMonth,
          );
      if (!mounted) return;
      final series = (res['series'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final xTitle = res['x_title'] as String? ?? '';
      context.read<AdminProvider>().setChartRevenue(series, xTitle);
    } catch (_) {
      if (!mounted) return;
      if (!silent) {
        showAppSnackBar(context, message: 'Gagal memuat grafik pendapatan.');
      }
    } finally {
      if (mounted) setState(() => _chartLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final user = context.watch<AuthProvider>().user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
          ),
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
        onRefresh: _refresh,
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

    final revenueToday = admin.statDouble('revenue_today');
    final todayLabel = admin.stats['revenue_today_label'] as String? ?? '';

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
                    Text(AppFormatters.formatCurrency(revenueToday),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    const Text('Pendapatan Hari Ini',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    if (todayLabel.trim().isNotEmpty)
                      Text(
                        todayLabel,
                        style: const TextStyle(color: Colors.white60, fontSize: 11),
                      ),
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
        _chartRevenueCard(admin),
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

  Widget _chartRevenueCard(AdminProvider admin) {
    final data = admin.chartRevenueSeries;
    final rawMax = data.fold<double>(0, (m, e) {
      final v = (e['revenue'] as num?)?.toDouble() ?? 0;
      return v > m ? v : m;
    });
    final rawMin = data.fold<double>(double.infinity, (m, e) {
      final v = (e['revenue'] as num?)?.toDouble() ?? 0;
      return v < m ? v : m;
    });
    final effectiveMin = rawMin == double.infinity ? 0 : rawMin;

    // "Nice" Y axis: start at 100rb (or lower neat multiple if data < 100rb),
    // interval from 1/2/2.5/5 x 10^n, 4-6 labels, no overlap.
    double niceInterval(double range, {required double plotHeightPx}) {
      if (range <= 0) return 50000;
      final maxLabels = math.max(3, (plotHeightPx / 30).floor()); // ~28-32px min gap
      final minLabels = 4;
      const steps = [1.0, 2.0, 2.5, 5.0, 10.0];
      double best = 50000;
      double bestScore = double.infinity;
      final baseMag = math.pow(10, (math.log(range / 4) / math.ln10).floor()).toDouble();
      for (final magMul in [0.01, 0.1, 1.0, 10.0, 100.0]) {
        final mag = baseMag * magMul;
        for (final s in steps) {
          final interval = s * mag;
          if (interval <= 0) continue;
          final ticks = (range / interval).ceil();
          if (ticks < minLabels || ticks > math.max(minLabels, maxLabels)) continue;
          final score = (ticks - 5).abs().toDouble() + (s == 2.5 ? 0.1 : 0.0);
          if (score < bestScore) {
            bestScore = score;
            best = interval;
          }
        }
      }
      if (bestScore == double.infinity) {
        for (final magMul in [0.01, 0.1, 1.0, 10.0, 100.0, 1000.0]) {
          final mag = baseMag * magMul;
          for (final s in steps) {
            final interval = s * mag;
            if (interval <= 0) continue;
            final ticks = (range / interval).ceil();
            if (ticks < 3 || ticks > 8) continue;
            final score = (ticks - 5).abs().toDouble();
            if (score < bestScore) { bestScore = score; best = interval; }
          }
        }
      }
      return best;
    }

    // minY: 100k default; if any data below 100k, drop to neat multiple below it.
    double minY = 100000;
    if (effectiveMin < 100000 && data.isNotEmpty) {
      // round down to a neat step below min
      final rough = math.max(10000, effectiveMin);
      final mag = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
      minY = (effectiveMin / mag).floor() * mag;
      if (minY < 0) minY = 0;
    }

    const plotHeightPx = 200.0; // SizedBox 250 minus bottom/axis space
    final targetMax = rawMax <= 0 ? (minY + 200000) : rawMax * 1.1;
    final range = (targetMax - minY).clamp(50000.0, double.infinity).toDouble();
    final yInterval = niceInterval(range, plotHeightPx: plotHeightPx);
    // keep minY at 100k baseline when possible; labels use (value-minY)%interval
    double niceMaxY = ((math.max(rawMax, minY + yInterval) * 1.1 - minY) / yInterval).ceil() * yInterval + minY;
    if (niceMaxY <= rawMax) niceMaxY += yInterval;
    // ensure 4-6 labels
    while (((niceMaxY - minY) / yInterval).round() < 4) { niceMaxY += yInterval; }
    while (((niceMaxY - minY) / yInterval).round() > 7) { niceMaxY += yInterval; }

    final years = admin.yearOptions.isNotEmpty
        ? admin.yearOptions
        : [DateTime.now().year];
    final monthLabels = {
      1: 'Januari', 2: 'Februari', 3: 'Maret', 4: 'April', 5: 'Mei', 6: 'Juni',
      7: 'Juli', 8: 'Agustus', 9: 'September', 10: 'Oktober', 11: 'November', 12: 'Desember',
    };
    final now = DateTime.now();
    final maxMonth = (_filterYear != 0 && _filterYear == now.year) ? now.month : 12;
    final availableMonths = List<int>.generate(maxMonth, (i) => i + 1);
    final currentWeek = (((now.day - 1) ~/ 7) + 1).clamp(1, 4).toInt();
    final maxWeek = (_filterYear == now.year && _filterMonth == now.month) ? currentWeek : 4;
    final availableWeeks = List<int>.generate(maxWeek, (i) => i + 1);
    String xTitle;
    if (_filterMonth != 0 && _weekInMonth != null) {
      xTitle = 'Mg $_weekInMonth - ${monthLabels[_filterMonth]} $_filterYear';
    } else if (_filterMonth != 0 && _filterYear != 0) {
      xTitle = '${monthLabels[_filterMonth]} $_filterYear';
    } else if (_filterMonth != 0) {
      xTitle = '${monthLabels[_filterMonth]} (Semua Tahun)';
    } else if (_filterYear != 0) {
      xTitle = '$_filterYear';
    } else {
      final earliest = years.isNotEmpty ? years.last : now.year;
      xTitle = 'Januari $earliest - ${monthLabels[now.month]} ${now.year}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header judul + tombol ekspor di sudut kanan.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Grafik Pendapatan',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      xTitle,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _compactExportButton(admin),
            ],
          ),
          const SizedBox(height: 12),
          // Filter grafik.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 110,
                child: DropdownButtonFormField<int>(
                  key: ValueKey('filter-year-$_filterYear'),
                  initialValue: _filterYear,
                  isExpanded: true,
                  style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Tahun',
                    labelStyle: TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('Semua', overflow: TextOverflow.ellipsis)),
                    ...years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))),
                  ],
                  onChanged: _chartLoading || _exporting
                      ? null
                      : (v) {
                          setState(() {
                            _filterYear = v ?? 0;
                            final now = DateTime.now();
                            if (_filterYear == now.year && _filterMonth > now.month) {
                              _filterMonth = now.month;
                            }
                            _weekInMonth = null;
                          });
                          _applyChartFilter();
                        },
                ),
              ),
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<int>(
                  key: ValueKey('filter-month-$_filterMonth'),
                  initialValue: _filterMonth,
                  isExpanded: true,
                  style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Bulan',
                    labelStyle: TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem(value: 0, child: Text('Semua', overflow: TextOverflow.ellipsis)),
                    ...availableMonths
                        .map((m) => DropdownMenuItem(value: m, child: Text(monthLabels[m]!, overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: _chartLoading || _exporting
                      ? null
                      : (v) {
                          setState(() {
                            _filterMonth = v ?? 0;
                            _weekInMonth = null;
                          });
                          _applyChartFilter();
                        },
                ),
              ),
              if (_filterMonth != 0 && _filterYear != 0)
                SizedBox(
                  width: 120,
                  child: DropdownButtonFormField<int?>(
                    key: ValueKey('week-in-month-$_weekInMonth'),
                    initialValue: _weekInMonth,
                    isExpanded: true,
                    style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Minggu ke',
                      labelStyle: TextStyle(fontSize: 12),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('Semua', overflow: TextOverflow.ellipsis)),
                      ...availableWeeks.map((w) => DropdownMenuItem<int?>(value: w, child: Text('Mg $w'))),
                    ],
                    onChanged: _chartLoading || _exporting
                        ? null
                        : (v) {
                            setState(() => _weekInMonth = v);
                            _applyChartFilter();
                          },
                  ),
                ),
              if (_chartLoading)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 340,
            child: data.isEmpty
                ? const Center(child: Text('Belum ada data pendapatan.', style: TextStyle(color: AppColors.textMuted)))
                : Padding(
                    padding: const EdgeInsets.only(left: 0, right: 8, top: 16, bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Text(
                              'Pendapatan (Rp.)',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final pointWidth = 56.0;
                              final minWidth = constraints.maxWidth;
                              final chartWidth = (data.length * pointWidth).clamp(minWidth, 5000.0).toDouble();
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: chartWidth,
                                  child: LineChart(
                                    LineChartData(
                                      minX: -0.4,
                                      maxX: (data.length - 1) + 0.4,
                                      minY: minY,
                                      maxY: niceMaxY,
                                      clipData: const FlClipData.none(),
                                      gridData: FlGridData(
                                        show: true,
                                        drawVerticalLine: false,
                                        horizontalInterval: yInterval,
                                        getDrawingHorizontalLine: (v) => FlLine(
                                          color: AppColors.border.withValues(alpha: 0.6),
                                          strokeWidth: 1,
                                        ),
                                      ),
                                borderData: FlBorderData(show: false),
                                lineTouchData: LineTouchData(
                                  handleBuiltInTouches: true,
                                  touchTooltipData: LineTouchTooltipData(
                                    getTooltipColor: (_) => Colors.white,
                                    tooltipRoundedRadius: 8,
                                    tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    fitInsideVertically: true,
                                    fitInsideHorizontally: true,
                                    getTooltipItems: (spots) => spots.map((spot) {
                                      final i = spot.x.toInt();
                                      if (i < 0 || i >= data.length) return null;
                                      final item = data[i];
                                      final title = (item['title'] ?? item['label'] ?? '').toString();
                                      final rev = (item['revenue'] as num?)?.toDouble() ?? 0;
                                      return LineTooltipItem(
                                        '$title\n${AppFormatters.formatCurrency(rev)}',
                                        const TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                                      );
                                    }).toList(),
                                  ),
                                ),
                                titlesData: FlTitlesData(
                                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 52,
                                      interval: yInterval,
                                      getTitlesWidget: (value, meta) {
                                        // Label hanya pada kelipatan interval dalam rentang [minY, niceMaxY].
                                        if (value < minY - 0.01 || value > niceMaxY + 0.01) return const SizedBox.shrink();
                                        final rem = ((value - minY) % yInterval).abs();
                                        final isTick = rem < 0.01 || (yInterval - rem).abs() < 0.01;
                                        if (!isTick) return const SizedBox.shrink();

                                        String label;
                                        if (value >= 1000000) {
                                          final jt = value / 1000000;
                                          label = jt % 1 == 0
                                              ? '${jt.toStringAsFixed(0)}jt'
                                              : '${jt.toStringAsFixed(jt * 10 % 1 == 0 ? 1 : 1).replaceAll('.', ',')}jt';
                                        } else {
                                          final rb = value / 1000;
                                          label = rb % 1 == 0 ? '${rb.toStringAsFixed(0)}rb' : '${rb.toStringAsFixed(1).replaceAll('.', ',')}rb';
                                        }
                                        // reserved width enough for longest label
                                        return Padding(
                                          padding: const EdgeInsets.only(right: 10),
                                          child: Text(label,
                                              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                              textAlign: TextAlign.right),
                                        );
                                      },
                                    ),
                                  ),
                                  bottomTitles: AxisTitles(
                                    axisNameWidget: Text(
                                      xTitle,
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                                    ),
                                    axisNameSize: 26,
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 32,
                                      interval: 1,
                                      getTitlesWidget: (value, meta) {
                                        // Render hanya pada indeks data integer yang valid (hindari duplikat dari margin minX/maxX).
                                        if ((value - value.roundToDouble()).abs() > 0.001) {
                                          return const SizedBox.shrink();
                                        }
                                        final i = value.round();
                                        if (i < 0 || i > data.length - 1) return const SizedBox.shrink();
                                        // Jangan render di luar rentang data (margin kiri/kanan).
                                        if (value < 0 || value > data.length - 1) return const SizedBox.shrink();

                                        // Interval dinamis berdasar jumlah titik agar tidak overlap.
                                        final n = data.length;
                                        int step;
                                        if (n <= 7) {
                                          step = 1; // minggu: tampilkan semua
                                        } else if (n <= 12) {
                                          step = 1; // tahun (12 bulan): tampilkan semua
                                        } else if (n <= 20) {
                                          step = 2;
                                        } else {
                                          step = 3; // bulan penuh (28-31): tiap 3 hari
                                        }
                                        final isFirst = i == 0;
                                        final isLast = i == n - 1;
                                        final isOnStep = i % step == 0;
                                        if (!isFirst && !isLast && !isOnStep) {
                                          return const SizedBox.shrink();
                                        }
                                        // Hindari label terakhir bertabrakan dengan label langkah sebelumnya.
                                        if (isLast && !isOnStep && step > 1) {
                                          final prevStepIndex = ((n - 1) ~/ step) * step;
                                          if ((n - 1) - prevStepIndex < 2) {
                                            return const SizedBox.shrink();
                                          }
                                        }

                                        return Padding(
                                          padding: const EdgeInsets.only(top: 8),
                                          child: Text(
                                            (data[i]['label'] ?? '').toString(),
                                            style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: [
                                      for (var i = 0; i < data.length; i++)
                                        FlSpot(i.toDouble(), (data[i]['revenue'] as num?)?.toDouble() ?? 0),
                                    ],
                                    isCurved: false,
                                    color: AppColors.primary,
                                    barWidth: 3,
                                    dotData: FlDotData(
                                      show: true,
                                      getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                                        radius: 5,
                                        color: Colors.white,
                                        strokeWidth: 3,
                                        strokeColor: AppColors.primary,
                                      ),
                                    ),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      color: AppColors.primary.withValues(alpha: 0.08),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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

