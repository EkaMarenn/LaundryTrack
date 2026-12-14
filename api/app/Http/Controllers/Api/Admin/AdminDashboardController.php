<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Models\Service;
use App\Models\User;
use App\Traits\ApiResponse;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AdminDashboardController extends Controller
{
    use ApiResponse;

    /**
     * Admin dashboard summary.
     */
    public function index(): JsonResponse
    {
        $counts = Order::selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $recent = Order::with(['user', 'service'])
            ->orderByDesc('created_at')
            ->limit(10)
            ->get();

        // Pendapatan hari ini berdasarkan tanggal pembayaran (zona waktu Asia/Jakarta).
        $revenueToday = (float) Order::where('payment_status', 'verified')
            ->whereNotNull('verified_at')
            ->whereDate('verified_at', today())
            ->sum('total_price');

        $monthNames = [1 => 'Januari', 2 => 'Februari', 3 => 'Maret', 4 => 'April',
            5 => 'Mei', 6 => 'Juni', 7 => 'Juli', 8 => 'Agustus',
            9 => 'September', 10 => 'Oktober', 11 => 'November', 12 => 'Desember'];
        $revenueTodayLabel = now()->day . ' ' . $monthNames[(int) now()->month] . ' ' . now()->year;

        $unpaidRevenue = (float) Order::where('payment_status', 'unpaid')
            ->whereNotNull('total_price')
            ->sum('total_price');

        // Default grafik: pendapatan harian pada minggu berjalan dalam bulan ini.
        $chartRevenue = $this->chartRevenueSeries((int) now()->year, (int) now()->month, $this->currentWeekInMonth());

        return $this->success([
            'stats' => [
                'total_orders' => (int) $counts->sum(),
                'new_orders' => (int) ($counts['order_received'] ?? 0),
                'washing' => (int) ($counts['washing'] ?? 0),
                'drying' => (int) ($counts['drying'] ?? 0),
                'ironing' => (int) ($counts['ironing'] ?? 0),
                'ready_for_pickup' => (int) ($counts['ready_for_pickup'] ?? 0),
                'completed' => (int) ($counts['completed'] ?? 0),
                'in_progress' => (int) (($counts['washing'] ?? 0) + ($counts['drying'] ?? 0) + ($counts['ironing'] ?? 0)),
                'total_customers' => User::where('role', 'customer')->count(),
                'total_services' => Service::count(),
                'revenue_today' => $revenueToday,
                'revenue_today_label' => $revenueTodayLabel,
                'revenue' => $revenueToday,
                'unpaid_revenue' => $unpaidRevenue,
                'orders_today' => Order::whereDate('created_at', today())->count(),
            ],
            'chart_revenue' => $chartRevenue,
            'year_options' => $this->availableYears(),
            'recent_orders' => $recent->map(fn (Order $order) => new OrderResource($order)),
        ]);
    }

    /**
     * Chart revenue series (drill-down: year → month → week → day).
     *
     * @return array{series: array<int, array{label:string,revenue:float}>, x_title:string}
     */
    private function chartRevenueSeries(?int $year, ?int $month, ?int $weekInMonth): array
    {
        $monthNames = [1 => 'Januari', 2 => 'Februari', 3 => 'Maret', 4 => 'April',
            5 => 'Mei', 6 => 'Juni', 7 => 'Juli', 8 => 'Agustus',
            9 => 'September', 10 => 'Oktober', 11 => 'November', 12 => 'Desember'];
        $monthShort = [1 => 'Jan', 2 => 'Feb', 3 => 'Mar', 4 => 'Apr',
            5 => 'Mei', 6 => 'Jun', 7 => 'Jul', 8 => 'Agu',
            9 => 'Sep', 10 => 'Okt', 11 => 'Nov', 12 => 'Des'];

        if ($month !== null) {
            // Case: specific month, all years.
            if ($year === null) {
                $start = Carbon::create(2024, 1, 1)->startOfMonth();
                $end = now()->endOfMonth();
                $rows = Order::where('payment_status', 'verified')
                    ->whereNotNull('verified_at')
                    ->whereMonth('paid_at', $month)
                    ->whereDate('verified_at', '>=', $start->copy()->startOfDay()->toDateString())
                    ->whereDate('verified_at', '<=', $end->copy()->endOfDay()->toDateString())
                    ->selectRaw('YEAR(paid_at) as y, SUM(total_price) as rev')
                    ->groupByRaw('YEAR(paid_at)')
                    ->get()
                    ->keyBy(fn ($r) => (string) $r->y);

                $series = [];
                $cursor = $start->copy();
                while ($cursor->lte($end)) {
                    $y = $cursor->year;
                    $series[] = [
                        'label' => $monthShort[$month] . ' ' . $y,
                        'title' => $monthNames[$month] . ' ' . $y,
                        'revenue' => (float) ($rows->get((string) $y)->rev ?? 0),
                    ];
                    $cursor = $cursor->copy()->addYear();
                }

                return ['series' => $series, 'x_title' => $monthNames[$month] . ' (Semua Tahun)'];
            }

            $monthStart = Carbon::create($year, $month, 1)->startOfMonth();
            $monthEnd = $monthStart->copy()->endOfMonth();
            $monthName = $monthNames[$month] . ' ' . $year;

            if ($weekInMonth !== null) {
                // Daily revenue for the selected week of the month.
                // Skip future dates (beyond today) — only show up to today.
                $weekStart = $monthStart->copy()->addDays(max(0, $weekInMonth - 1) * 7);
                $weekEnd = $weekInMonth >= 4 ? $monthEnd : $weekStart->copy()->addDays(6);
                $today = now()->copy()->startOfDay();

                $series = [];
                $cursor = $weekStart->copy();
                while ($cursor->lte($weekEnd)) {
                    if ($cursor->copy()->startOfDay()->gt($today)) break; // no future dates
                    $series[] = [
                        'label' => $cursor->format('d/M'),
                        'title' => $cursor->day . ' ' . $monthNames[$cursor->month] . ' ' . $cursor->year,
                        'revenue' => $this->paidSum($cursor->copy()->startOfDay(), $cursor->copy()->endOfDay()),
                    ];
                    $cursor = $cursor->copy()->addDay();
                }

                return [
                    'series' => $series,
                    'x_title' => 'Minggu ke-' . $weekInMonth . ' (' . $monthName . ')',
                ];
            }

            // 4 weekly buckets: Mg 1 (1-7), Mg 2 (8-14), Mg 3 (15-21), Mg 4 (22-end).
            // Skip buckets entirely in the future.
            $bucketRanges = [
                [1, 7],
                [8, 14],
                [15, 21],
                [22, $monthEnd->day],
            ];
            $today = now()->copy()->startOfDay();
            $series = [];
            foreach ($bucketRanges as $idx => [$fromDay, $toDay]) {
                $bucketStart = Carbon::create($year, $month, $fromDay)->startOfDay();
                if ($bucketStart->gt($today)) continue; // skip future buckets
                $bucketEnd = Carbon::create($year, $month, $toDay)->endOfDay();
                $series[] = [
                    'label' => 'Mg ' . ($idx + 1),
                    'title' => 'Mg ' . ($idx + 1) . ' - ' . $monthName,
                    'revenue' => $this->paidSum($bucketStart, $bucketEnd),
                ];
            }

            return ['series' => $series, 'x_title' => $monthName];
        }

        // Monthly mode.
        if ($year !== null) {
            $start = Carbon::create($year, 1, 1)->startOfMonth();
            $end = $year === (int) now()->year ? now()->endOfMonth() : Carbon::create($year, 12, 31)->endOfMonth();
            $xTitle = (string) $year;
        } else {
            $start = Carbon::create(2024, 1, 1)->startOfMonth();
            $end = now()->endOfMonth();
            $xTitle = 'Januari 2024 - ' . $monthNames[(int) now()->month] . ' ' . now()->year;
        }

        $rows = Order::where('payment_status', 'verified')
            ->whereNotNull('verified_at')
            ->whereDate('verified_at', '>=', $start->copy()->startOfDay()->toDateString())
            ->whereDate('verified_at', '<=', $end->copy()->endOfDay()->toDateString())
            ->selectRaw('YEAR(paid_at) as y, MONTH(paid_at) as m, SUM(total_price) as rev')
            ->groupByRaw('YEAR(paid_at), MONTH(paid_at)')
            ->get()
            ->keyBy(fn ($r) => (string) ($r->y . '-' . $r->m));

        $series = [];
        $cursor = $start->copy();
        while ($cursor->lte($end)) {
            $key = $cursor->year . '-' . $cursor->month;
            $series[] = [
                'label' => $monthShort[$cursor->month] . ' ' . $cursor->format('y'),
                'title' => $monthNames[$cursor->month] . ' ' . $cursor->year,
                'revenue' => (float) ($rows->get($key)->rev ?? 0),
            ];
            $cursor = $cursor->copy()->addMonth();
        }

        return ['series' => $series, 'x_title' => $xTitle];
    }

    private function paidSum(Carbon $from, Carbon $to): float
    {
        return (float) Order::where('payment_status', 'verified')
            ->whereNotNull('verified_at')
            ->whereDate('verified_at', '>=', $from->copy()->startOfDay()->toDateString())
            ->whereDate('verified_at', '<=', $to->copy()->endOfDay()->toDateString())
            ->sum('total_price');
    }

    /**
     * Get the current week number (Mg 1–4) based on day-of-month buckets:
     * Mg 1: 1–7, Mg 2: 8–14, Mg 3: 15–21, Mg 4: 22–end of month.
     * Returns 1–4 for the current day, or 1 if day is before the 1st bucket.
     */
    private function currentWeekInMonth(): int
    {
        $day = (int) now()->day;
        if ($day >= 22) return 4;
        if ($day >= 15) return 3;
        if ($day >= 8) return 2;
        return 1;
    }

    /**
     * Distinct years available from order data (desc), from earliest order year to current year.
     */
    private function availableYears(): array
    {
        $years = Order::query()
            ->selectRaw('DISTINCT YEAR(created_at) as y')
            ->orderByDesc('y')
            ->pluck('y')
            ->map(fn ($y) => (int) $y)
            ->values()
            ->all();

        if (empty($years)) {
            $years = [(int) now()->year];
        }
        return $years;
    }

    /**
     * Chart revenue endpoint (drill-down: year → month → week → day).
     */
    public function chartRevenue(Request $request): JsonResponse
    {
        $year = $request->query('year') !== null ? (int) $request->query('year') : null;
        $month = $request->query('month') !== null ? (int) $request->query('month') : null;
        $weekInMonth = $request->query('week_in_month') !== null ? max(1, min(4, (int) $request->query('week_in_month'))) : null;

        // Clamp future periods.
        $now = now();
        if ($year !== null && $year > (int) $now->year) $year = (int) $now->year;
        if ($year !== null && $year === (int) $now->year) {
            if ($month !== null && $month > (int) $now->month) $month = (int) $now->month;
            if ($month !== null && $month === (int) $now->month && $weekInMonth !== null && $weekInMonth > $this->currentWeekInMonth()) {
                $weekInMonth = $this->currentWeekInMonth();
            }
        }

        return $this->success([
            'chart_revenue' => $this->chartRevenueSeries($year, $month, $weekInMonth),
            'year_options' => $this->availableYears(),
        ]);
    }

    /**
     * Export yearly paid revenue summary as CSV.
     */
    public function exportYearlyRevenue(Request $request): StreamedResponse
    {
        $year = $request->query('year'); // null or "0" means all years
        $allYears = $year === null || $year === '0';
        $filterYear = $allYears ? null : (int) $year;

        $query = Order::where('payment_status', 'verified')
            ->whereNotNull('verified_at')
            ->selectRaw('YEAR(paid_at) as year, MONTH(paid_at) as month, COUNT(*) as orders_count, SUM(total_price) as revenue');
        if ($filterYear !== null) {
            $query->whereYear('paid_at', $filterYear);
        }
        $rows = $query->groupByRaw('YEAR(paid_at), MONTH(paid_at)')
            ->orderByRaw('YEAR(paid_at), MONTH(paid_at)')
            ->get()
            ->keyBy(fn ($r) => (string) ($r->year . '-' . $r->month));

        $monthNames = [
            1 => 'Januari', 2 => 'Februari', 3 => 'Maret', 4 => 'April',
            5 => 'Mei', 6 => 'Juni', 7 => 'Juli', 8 => 'Agustus',
            9 => 'September', 10 => 'Oktober', 11 => 'November', 12 => 'Desember',
        ];

        $filename = $allYears ? 'pendapatan-tahunan-semua-tahun.csv' : "pendapatan-tahunan-{$filterYear}.csv";

        return response()->streamDownload(function () use ($rows, $monthNames, $filterYear, $allYears) {
            $out = fopen('php://output', 'w');
            // UTF-8 BOM for Excel
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, ['Tahun', 'Bulan', 'Jumlah Pesanan Lunas', 'Total Pendapatan (Rp)']);

            $start = $allYears ? Carbon::create(2024, 1, 1) : Carbon::create($filterYear, 1, 1);
            $end = $allYears ? now()->endOfMonth() : Carbon::create($filterYear, 12, 31)->endOfMonth();

            $totalOrders = 0;
            $totalRevenue = 0.0;
            $currentYear = null;
            $yearOrders = 0;
            $yearRevenue = 0.0;

            $cursor = $start->copy()->startOfMonth();
            while ($cursor->lte($end)) {
                $y = $cursor->year;
                $m = $cursor->month;

                if ($currentYear !== null && $y !== $currentYear) {
                    fputcsv($out, [$currentYear, 'TOTAL', $yearOrders, number_format($yearRevenue, 2, '.', '')]);
                    $yearOrders = 0;
                    $yearRevenue = 0.0;
                }
                $currentYear = $y;

                $row = $rows->get($y . '-' . $m);
                $count = $row ? (int) $row->orders_count : 0;
                $revenue = $row ? (float) $row->revenue : 0.0;

                $yearOrders += $count;
                $yearRevenue += $revenue;
                $totalOrders += $count;
                $totalRevenue += $revenue;

                fputcsv($out, [$y, $monthNames[$m] ?? $m, $count, number_format($revenue, 2, '.', '')]);
                $cursor = $cursor->copy()->addMonth();
            }
            if ($currentYear !== null) {
                fputcsv($out, [$currentYear, 'TOTAL', $yearOrders, number_format($yearRevenue, 2, '.', '')]);
            }
            fputcsv($out, [$allYears ? 'SEMUA TAHUN' : $filterYear, 'GRAND TOTAL', $totalOrders, number_format($totalRevenue, 2, '.', '')]);
            fclose($out);
        }, $filename, [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }
}