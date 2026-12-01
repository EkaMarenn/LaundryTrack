import 'package:flutter/foundation.dart';

import '../models/service.dart';
import '../repositories/service_repository.dart';
import '../../utils/error_message.dart';

class ServiceProvider extends ChangeNotifier {
  ServiceProvider({required this._repository});

  final ServiceRepository _repository;

  List<Service> _services = [];
  bool _loading = false;
  String? _error;

  List<Service> get services => _services;
  bool get loading => _loading;
  String? get error => _error;

  /// Customer-facing list (available only).
  Future<void> fetchAvailable() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _services = await _repository.fetchAvailableServices();
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Admin-facing list (all services).
  Future<void> fetchAll() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _services = await _repository.fetchAllServices();
    } catch (e) {
      _error = readableError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> createService(Map<String, dynamic> payload) async {
    try {
      final service = await _repository.createService(payload);
      _services.insert(0, service);
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateService(int id, Map<String, dynamic> payload) async {
    try {
      final service = await _repository.updateService(id, payload);
      final index = _services.indexWhere((s) => s.id == id);
      if (index != -1) _services[index] = service;
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleService(int id) async {
    try {
      final service = await _repository.toggleService(id);
      final index = _services.indexWhere((s) => s.id == id);
      if (index != -1) _services[index] = service;
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteService(int id) async {
    try {
      await _repository.deleteService(id);
      _services.removeWhere((s) => s.id == id);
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
}

