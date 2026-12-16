import 'package:flutter/foundation.dart';

import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../../utils/error_message.dart';

class CustomerDashboardProvider extends ChangeNotifier {
  CustomerDashboardProvider({required this._repository});

  final OrderRepository _repository;

  bool _loading = false;
  bool _fetching = false;
  String? _error;
  Map<String, dynamic> _stats = {};
  List<Order> _activeOrders = [];
  List<Order> _recentOrders = [];

  bool get loading => _loading;
  String? get error => _error;
  Map<String, dynamic> get stats => _stats;
  List<Order> get activeOrders => _activeOrders;
  List<Order> get recentOrders => _recentOrders;

  int stat(String key) => (_stats[key] as num?)?.toInt() ?? 0;

  Future<void> fetch({bool silent = false}) async {
    if (_fetching) return;
    _fetching = true;
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final data = await _repository.fetchDashboard();
      _stats = Map<String, dynamic>.from(data['stats'] ?? {});
      _activeOrders = List<Order>.from(data['active_orders'] ?? []);
      _recentOrders = List<Order>.from(data['recent_orders'] ?? []);
      _error = null;
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      _fetching = false;
      notifyListeners();
    }
  }

  void reset({bool notify = true}) {
    _stats = {};
    _activeOrders = [];
    _recentOrders = [];
    _error = null;
    _loading = false;
    _fetching = false;
    if (notify) notifyListeners();
  }
}
