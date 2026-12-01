import '../api_client.dart';
import '../models/user.dart';

class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  Future<User> login({required String email, required String password}) async {
    final response = await _client.guard(() => _client.dio.post('/login', data: {
          'email': email,
          'password': password,
        }));

    final data = response.data['data'] as Map<String, dynamic>;
    final token = data['token'] as String;
    final user = User.fromJson(Map<String, dynamic>.from(data['user'] as Map));

    await _client.saveToken(token);
    await _client.saveUser(user.toJson());

    return user;
  }

  Future<User> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    String? address,
  }) async {
    final response = await _client.guard(() => _client.dio.post('/register', data: {
          'name': name,
          'email': email,
          'password': password,
          'password_confirmation': password,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          if (address != null && address.isNotEmpty) 'address': address,
        }));

    final data = response.data['data'] as Map<String, dynamic>;
    final token = data['token'] as String;
    final user = User.fromJson(Map<String, dynamic>.from(data['user'] as Map));

    await _client.saveToken(token);
    await _client.saveUser(user.toJson());

    return user;
  }

  Future<void> logout() async {
    try {
      await _client.guard(() => _client.dio.post('/logout'));
    } catch (_) {
      // Ignore network errors during logout.
    } finally {
      await _client.clearToken();
      await _client.clearUser();
    }
  }

  Future<User> me() async {
    final response = await _client.guard(() => _client.dio.get('/me'));
    final user = User.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));

    await _client.saveUser(user.toJson());

    return user;
  }

  Future<User> updateProfile(Map<String, dynamic> data) async {
    final response = await _client.guard(() => _client.dio.put('/profile', data: data));

    final user = User.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));

    await _client.saveUser(user.toJson());

    return user;
  }
}

