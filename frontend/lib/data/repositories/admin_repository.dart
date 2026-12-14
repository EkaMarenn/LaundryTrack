import 'package:dio/dio.dart';

import '../api_client.dart';
import '../models/order.dart';
import '../models/user.dart';

class AdminRepository {
  AdminRepository(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> createPaymentLink(int orderId) async {
    final response = await _client.guard(() => _client.dio.post(
          '/admin/orders/$orderId/payment-link',
        ));
    return Map<String, dynamic>.from(response.data['data'] as Map);
  }

  Future<Map<String, dynamic>> fetchDashboard() async {
    final response = await _client.guard(() => _client.dio.get('/admin/dashboard'));
    final data = response.data['data'] as Map<String, dynamic>;

    final stats = Map<String, dynamic>.from(data['stats'] ?? {});
    final chartRevenue = (data['chart_revenue'] as Map<String, dynamic>? ?? {});
    final series = chartRevenue['series'] as List<dynamic>? ?? [];
    final xTitle = chartRevenue['x_title'] as String? ?? '';
    final yearOptions = (data['year_options'] as List<dynamic>? ?? [])
        .map((e) => (e as num).toInt())
        .toList();
    final recentOrders = (data['recent_orders'] as List<dynamic>? ?? [])
        .map((e) => Order.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    return {
      'stats': stats,
      'chart_revenue_series': series,
      'chart_revenue_x_title': xTitle,
      'year_options': yearOptions,
      'recent_orders': recentOrders,
    };
  }

  Future<Map<String, dynamic>> fetchChartRevenue({
    int? year,
    int? month,
    int? weekInMonth,
  }) async {
    final query = <String, dynamic>{};
    if (year != null) query['year'] = year;
    if (month != null) query['month'] = month;
    if (weekInMonth != null) query['week_in_month'] = weekInMonth;

    final response = await _client.guard(() => _client.dio.get(
          '/admin/dashboard/chart-revenue',
          queryParameters: query,
        ));

    final data = response.data['data'] as Map<String, dynamic>;
    final series = (data['chart_revenue']?['series'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final yearOptions = (data['year_options'] as List<dynamic>? ?? [])
        .map((e) => (e as num).toInt())
        .toList();
    final xTitle = data['chart_revenue']?['x_title'] as String? ?? '';
    return {'series': series, 'year_options': yearOptions, 'x_title': xTitle};
  }

  Future<List<int>> exportYearlyRevenueCsv(int year) async {
    final response = await _client.guard(() => _client.dio.get<List<int>>(
          '/admin/dashboard/export-yearly',
          queryParameters: {'year': year},
          options: Options(responseType: ResponseType.bytes),
        ));

    return response.data ?? <int>[];
  }

  Future<OrderPage> fetchOrders({
    String? status,
    String? search,
    String? date,
    String? dateFrom,
    String? dateTo,
    int? month,
    int? year,
    String? paymentStatus,
    int? serviceId,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (date != null && date.isNotEmpty) query['date'] = date;
    if (dateFrom != null && dateFrom.isNotEmpty) query['date_from'] = dateFrom;
    if (dateTo != null && dateTo.isNotEmpty) query['date_to'] = dateTo;
    if (month != null) query['month'] = month;
    if (year != null) query['year'] = year;
    if (paymentStatus != null && paymentStatus.isNotEmpty) query['payment_status'] = paymentStatus;
    if (serviceId != null) query['service_id'] = serviceId;
    query['per_page'] = 15;

    final response = await _client.guard(() => _client.dio.get(
          '/admin/orders',
          queryParameters: query,
        ));

    return OrderPage.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<List<int>> exportOrdersCsv({
    String? status,
    String? search,
    String? date,
    String? dateFrom,
    String? dateTo,
    int? month,
    int? year,
    String? paymentStatus,
    int? serviceId,
  }) async {
    final query = <String, dynamic>{};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (date != null && date.isNotEmpty) query['date'] = date;
    if (dateFrom != null && dateFrom.isNotEmpty) query['date_from'] = dateFrom;
    if (dateTo != null && dateTo.isNotEmpty) query['date_to'] = dateTo;
    if (month != null) query['month'] = month;
    if (year != null) query['year'] = year;
    if (paymentStatus != null && paymentStatus.isNotEmpty) query['payment_status'] = paymentStatus;
    if (serviceId != null) query['service_id'] = serviceId;

    final response = await _client.guard(() => _client.dio.get<List<int>>(
          '/admin/orders/export',
          queryParameters: query,
          options: Options(responseType: ResponseType.bytes),
        ));

    return response.data ?? <int>[];
  }

  Future<Order> fetchOrderDetail(int orderId) async {
    final response = await _client.guard(() => _client.dio.get('/admin/orders/$orderId'));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> createOrder({
    required int userId,
    required int serviceId,
    required double weightKg,
    required String notes,
    DateTime? estimatedCompletionAt,
  }) async {
    final response = await _client.guard(() => _client.dio.post('/admin/orders', data: {
          'user_id': userId,
          'service_id': serviceId,
          'weight_kg': weightKg,
          'notes': notes,
          if (estimatedCompletionAt != null)
            'estimated_completion_at': estimatedCompletionAt.toUtc().toIso8601String(),
        }));

    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> inputWeight(int orderId, double weightKg) async {
    final response = await _client.guard(() => _client.dio.put(
          '/admin/orders/$orderId/weight',
          data: {'weight_kg': weightKg},
        ));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> updateOrder(int orderId, Map<String, dynamic> data) async {
    final response = await _client.guard(() => _client.dio.put('/admin/orders/$orderId', data: data));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> confirmOrder(int orderId) async {
    final response = await _client.guard(() => _client.dio.post(
          '/admin/orders/$orderId/confirm',
        ));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> updateStatus(int orderId, String status, {String? notes}) async {
    final response = await _client.guard(() => _client.dio.put(
          '/admin/orders/$orderId/status',
          data: {'status': status, if (notes != null && notes.isNotEmpty) 'notes': notes},
        ));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> updatePaymentStatus(int orderId, String paymentStatus) async {
    final response = await _client.guard(() => _client.dio.put(
          '/admin/orders/$orderId/payment-status',
          data: {'payment_status': paymentStatus},
        ));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<List<CustomerSummary>> fetchCustomers({String? search}) async {
    final query = <String, dynamic>{};
    if (search != null && search.isNotEmpty) query['search'] = search;

    query['per_page'] = 50;

    final response = await _client.guard(() => _client.dio.get(
          '/admin/customers',
          queryParameters: query,
        ));

    final data = response.data['data'] as Map<String, dynamic>;
    return (data['items'] as List<dynamic>? ?? [])
        .map((e) => CustomerSummary.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<CustomerDetail> fetchCustomerDetail(int customerId) async {
    final response = await _client.guard(() => _client.dio.get('/admin/customers/$customerId'));
    final data = response.data['data'] as Map<String, dynamic>;

    return CustomerDetail(
      customer: User.fromJson(Map<String, dynamic>.from(data['customer'] as Map)),
      orders: (data['orders'] as List<dynamic>? ?? [])
          .map((e) => Order.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      stats: Map<String, dynamic>.from(data['stats'] ?? {}),
    );
  }
}

class CustomerSummary {
  const CustomerSummary({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.address,
    required this.ordersCount,
    this.createdAt,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String? address;
  final int ordersCount;
  final DateTime? createdAt;

  factory CustomerSummary.fromJson(Map<String, dynamic> json) {
    return CustomerSummary(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      ordersCount: (json['orders_count'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] is String ? DateTime.tryParse(json['created_at'] as String)?.toLocal() : null,
    );
  }
}

class CustomerDetail {
  const CustomerDetail({
    required this.customer,
    required this.orders,
    required this.stats,
  });

  final User customer;
  final List<Order> orders;
  final Map<String, dynamic> stats;
}

