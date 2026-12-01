import 'package:flutter/foundation.dart';

import '../api_client.dart';
import '../repositories/auth_repository.dart';
import '../models/user.dart';
import '../../utils/error_message.dart';

enum AuthState { initial, loading, authenticated, guest }

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this._repository});

  final AuthRepository _repository;

  AuthState _state = AuthState.initial;
  User? _user;
  String? _error;
  bool _justLoggedIn = false;

  AuthState get state => _state;
  User? get user => _user;
  String? get error => _error;
  bool get isAuthenticated => _state == AuthState.authenticated;
  bool get isAdmin => _user?.isAdmin ?? false;
  bool get isLoading => _state == AuthState.loading;
  bool get justLoggedIn => _justLoggedIn;

  void clearJustLoggedIn() {
    if (!_justLoggedIn) return;
    _justLoggedIn = false;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<void> init() async {
    _state = AuthState.initial;
    notifyListeners();

    try {
      final token = ApiClient().getToken();
      final cachedUser = await ApiClient().getUser();

      if (token == null || cachedUser == null) {
        _state = AuthState.guest;
        notifyListeners();
        return;
      }

      _user = User.fromJson(cachedUser);
      _state = AuthState.authenticated;

      // Refresh in background
      refresh().ignore();

      notifyListeners();
    } catch (_) {
      _state = AuthState.guest;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _state = AuthState.loading;
    _error = null;
    notifyListeners();

    try {
      _user = await _repository.login(email: email, password: password);
      _state = AuthState.authenticated;
      _justLoggedIn = true;
      notifyListeners();
      return true;
    } catch (e) {
      _error = readableError(e);
      _state = AuthState.guest;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    String? address,
  }) async {
    _state = AuthState.loading;
    _error = null;
    notifyListeners();

    try {
      _user = await _repository.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        address: address,
      );
      _state = AuthState.authenticated;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _state = AuthState.guest;
      notifyListeners();
      return false;
    }
  }

  Future<bool> refresh() async {
    try {
      _user = await _repository.me();
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProfile(Map<String, dynamic> data) async {
    try {
      _user = await _repository.updateProfile(data);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    _user = null;
    _state = AuthState.guest;
    notifyListeners();
  }
}

