import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../../utils/error_message.dart';

class CustomerOrderProvider extends ChangeNotifier {
  CustomerOrderProvider({required this._repository});

  final OrderRepository _repository;

  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  List<Order> _orders = [];
  Order? _selectedOrder;
  TrackingData? _tracking;
  final Map<int, TrackingData> _trackingById = {};
  int _page = 1;
  int _lastPage = 1;
  String? _statusFilter;

  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  List<Order> get orders => _orders;
  Order? get selectedOrder => _selectedOrder;
  TrackingData? get tracking => _tracking;

  /// Tracking data cached per order so multiple screens can safely coexist.
  TrackingData? trackingFor(int orderId) => _trackingById[orderId];
  bool get hasMore => _page < _lastPage;
  String? get statusFilter => _statusFilter;

  Future<void> fetchOrders({String? status, bool silent = false}) async {
    _statusFilter = status;
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final page = await _repository.fetchMyOrders(status: status, page: 1, perPage: 20);
      _orders = page.items;
      _page = page.currentPage;
      _lastPage = page.lastPage;
      _error = null;
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !hasMore) return;
    _loadingMore = true;
    notifyListeners();
    try {
      final next = _page + 1;
      final page = await _repository.fetchMyOrders(status: _statusFilter, page: next, perPage: 20);
      final existingIds = _orders.map((e) => e.id).toSet();
      _orders = [..._orders, ...page.items.where((o) => !existingIds.contains(o.id))];
      _page = page.currentPage;
      _lastPage = page.lastPage;
      _error = null;
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loadingMore = false;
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

  void reset({bool notify = true}) {
    _orders = [];
    _selectedOrder = null;
    _tracking = null;
    _trackingById.clear();
    _error = null;
    _loading = false;
    _loadingMore = false;
    _page = 1;
    _lastPage = 1;
    _statusFilter = null;
    if (notify) notifyListeners();
  }
}
