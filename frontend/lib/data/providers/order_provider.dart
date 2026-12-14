import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../../utils/error_message.dart';

class CustomerOrderProvider extends ChangeNotifier {
  CustomerOrderProvider({required this._repository});

  final OrderRepository _repository;

  bool _loading = false;
  String? _error;
  List<Order> _orders = [];
  Order? _selectedOrder;
  TrackingData? _tracking;
  final Map<int, TrackingData> _trackingById = {};
  int _page = 1;
  int _lastPage = 1;
  String? _statusFilter;

  bool get loading => _loading;
  String? get error => _error;
  List<Order> get orders => _orders;
  Order? get selectedOrder => _selectedOrder;
  TrackingData? get tracking => _tracking;

  /// Tracking data cached per order so multiple screens can safely coexist.
  TrackingData? trackingFor(int orderId) => _trackingById[orderId];
  bool get hasMore => _page < _lastPage;
  String? get statusFilter => _statusFilter;

  Future<void> fetchOrders({String? status}) async {
    _statusFilter = status;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final page = await _repository.fetchMyOrders(status: status);
      _orders = page.items;
      _page = page.currentPage;
      _lastPage = page.lastPage;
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

  Future<bool> fetchTracking(int id) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final tracking = await _repository.fetchTracking(id);
      _tracking = tracking;
      _trackingById[id] = tracking;
      _selectedOrder = tracking.order;
      return true;
    } catch (e) {
      _error = readableError(e);
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<Order?> createOrder({
    required int serviceId,
    required String notes,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final order = await _repository.createOrder(
        serviceId: serviceId,
        notes: notes,
      );
      _orders.insert(0, order);
      _selectedOrder = order;
      return order;
    } catch (e) {
      _error = readableError(e);
      return null;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> setPaymentMethod(int orderId, String method, {String? channel}) async {
    try {
      final updated = await _repository.setPaymentMethod(orderId, method, channel: channel);
      _selectedOrder = updated;
      _trackingById[orderId] = TrackingData(order: updated, timeline: _trackingById[orderId]?.timeline ?? []);
      final idx = _orders.indexWhere((o) => o.id == updated.id);
      if (idx != -1) _orders[idx] = updated;
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> markPaid(int orderId) async {
    try {
      final updated = await _repository.markPaid(orderId);
      _selectedOrder = updated;
      _trackingById[orderId] = TrackingData(order: updated, timeline: _trackingById[orderId]?.timeline ?? []);
      final idx = _orders.indexWhere((o) => o.id == updated.id);
      if (idx != -1) _orders[idx] = updated;
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void reset() {
    _orders = [];
    _selectedOrder = null;
    _tracking = null;
    _trackingById.clear();
    _error = null;
    _loading = false;
    _page = 1;
    _lastPage = 1;
    _statusFilter = null;
    notifyListeners();
  }
}

