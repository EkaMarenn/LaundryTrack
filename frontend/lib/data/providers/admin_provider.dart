import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../repositories/admin_repository.dart';
import '../../utils/error_message.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider({required this._repository});

  final AdminRepository _repository;

  bool _loading = false;
  String? _error;
  Map<String, dynamic> _stats = {};
  List<Order> _recentOrders = [];
  List<Order> _orders = [];
  List<CustomerSummary> _customers = [];
  CustomerDetail? _customerDetail;
  Order? _selectedOrder;

  bool get loading => _loading;
  String? get error => _error;
  Map<String, dynamic> get stats => _stats;
  List<Order> get recentOrders => _recentOrders;
  List<Order> get orders => _orders;
  List<CustomerSummary> get customers => _customers;
  CustomerDetail? get customerDetail => _customerDetail;
  Order? get selectedOrder => _selectedOrder;

  int stat(String key) => (_stats[key] as num?)?.toInt() ?? 0;
  double statDouble(String key) => (_stats[key] as num?)?.toDouble() ?? 0;

  Future<void> fetchDashboard() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _repository.fetchDashboard();
      _stats = Map<String, dynamic>.from(data['stats'] ?? {});
      _recentOrders = List<Order>.from(data['recent_orders'] ?? []);
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> fetchOrders({
    String? status,
    String? search,
    String? date,
    String? dateFrom,
    String? dateTo,
    int? month,
    int? year,
    String? paymentStatus,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final page = await _repository.fetchOrders(
        status: status,
        search: search,
        date: date,
        dateFrom: dateFrom,
        dateTo: dateTo,
        month: month,
        year: year,
        paymentStatus: paymentStatus,
      );
      _orders = page.items;
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> fetchOrderDetail(int id) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _selectedOrder = await _repository.fetchOrderDetail(id);
      return true;
    } catch (e) {
      _error = readableError(e);
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStatus(int id, String status, {String? notes}) async {
    try {
      final updated = await _repository.updateStatus(id, status, notes: notes);
      _selectedOrder = updated;
      _replaceOrder(updated);
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateOrder(int id, Map<String, dynamic> data) async {
    try {
      final updated = await _repository.updateOrder(id, data);
      _selectedOrder = updated;
      _replaceOrder(updated);
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> inputWeight(int id, double weightKg) async {
    try {
      final updated = await _repository.inputWeight(id, weightKg);
      _selectedOrder = updated;
      _replaceOrder(updated);
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> updatePaymentStatus(int id, String paymentStatus) async {
    try {
      final updated = await _repository.updatePaymentStatus(id, paymentStatus);
      _selectedOrder = updated;
      _replaceOrder(updated);
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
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
  }) async {
    try {
      return await _repository.exportOrdersCsv(
        status: status,
        search: search,
        date: date,
        dateFrom: dateFrom,
        dateTo: dateTo,
        month: month,
        year: year,
        paymentStatus: paymentStatus,
      );
    } catch (e) {
      _error = readableError(e);
      rethrow;
    }
  }

  Future<Order?> createOrder({
    required int userId,
    required int serviceId,
    required String notes,
    DateTime? estimatedCompletionAt,
  }) async {
    try {
      final order = await _repository.createOrder(
        userId: userId,
        serviceId: serviceId,
        notes: notes,
        estimatedCompletionAt: estimatedCompletionAt,
      );
      _orders.insert(0, order);
      _recentOrders.insert(0, order);
      notifyListeners();
      return order;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return null;
    }
  }

  Future<void> fetchCustomers({String? search}) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _customers = await _repository.fetchCustomers(search: search);
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> fetchCustomerDetail(int id) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _customerDetail = await _repository.fetchCustomerDetail(id);
      return true;
    } catch (e) {
      _error = readableError(e);
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void _replaceOrder(Order updated) {
    final index = _orders.indexWhere((o) => o.id == updated.id);
    if (index != -1) _orders[index] = updated;
    final recentIndex = _recentOrders.indexWhere((o) => o.id == updated.id);
    if (recentIndex != -1) _recentOrders[recentIndex] = updated;
  }
}

