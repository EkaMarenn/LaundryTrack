import '../api_client.dart';
import '../models/order.dart';

class OrderRepository {
  OrderRepository(this._client);

  final ApiClient _client;

  Future<OrderPage> fetchMyOrders({
    String? status,
    String? search,
    int page = 1,
    int perPage = 20,
  }) async {
    final query = <String, dynamic>{'page': page};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (search != null && search.isNotEmpty) query['search'] = search;
    if (perPage > 0) query['per_page'] = perPage;

    final response = await _client.guard(() => _client.dio.get(
          '/customer/orders',
          queryParameters: query,
        ));

    return OrderPage.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> fetchOrderDetail(int orderId) async {
    final response = await _client.guard(() => _client.dio.get('/customer/orders/$orderId'));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<TrackingData> fetchTracking(int orderId) async {
    final response = await _client.guard(() => _client.dio.get('/customer/orders/$orderId/tracking'));
    return TrackingData.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> createOrder({
    required int serviceId,
    required String notes,
  }) async {
    final response = await _client.guard(() => _client.dio.post('/customer/orders', data: {
          'service_id': serviceId,
          'notes': notes,
        }));

    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> setPaymentMethod(int orderId, String method, {String? channel}) async {
    final data = <String, dynamic>{
      'payment_method': method,
    };
    if (channel != null) data['payment_channel'] = channel;

    final response = await _client.guard(() => _client.dio.put(
          '/customer/orders/$orderId/payment-method',
          data: data,
        ));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Order> markPaid(int orderId) async {
    final response = await _client.guard(() => _client.dio.post(
          '/customer/orders/$orderId/mark-paid',
        ));
    return Order.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Map<String, dynamic>> fetchSummary() async {
    final response = await _client.guard(() => _client.dio.get('/customer/orders/summary'));
    return Map<String, dynamic>.from(response.data['data'] as Map);
  }

  Future<Map<String, dynamic>> fetchDashboard() async {
    final response = await _client.guard(() => _client.dio.get('/customer/dashboard'));
    final data = response.data['data'] as Map<String, dynamic>;

    return {
      'stats': Map<String, dynamic>.from(data['stats'] ?? {}),
      'active_orders': (data['active_orders'] as List<dynamic>? ?? [])
          .map((e) => Order.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      'recent_orders': (data['recent_orders'] as List<dynamic>? ?? [])
          .map((e) => Order.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    };
  }
}

