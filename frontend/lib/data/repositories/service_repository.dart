import '../api_client.dart';
import '../models/service.dart';

class ServiceRepository {
  ServiceRepository(this._client);

  final ApiClient _client;

  Future<List<Service>> fetchAvailableServices() async {
    final response = await _client.guard(() => _client.dio.get('/services'));
    final data = response.data['data'] as List<dynamic>;

    return data
        .map((e) => Service.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<Service>> fetchAllServices() async {
    final response = await _client.guard(() => _client.dio.get('/admin/services'));
    final data = response.data['data'] as List<dynamic>;

    return data
        .map((e) => Service.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Service> createService(Map<String, dynamic> payload) async {
    final response = await _client.guard(() => _client.dio.post('/admin/services', data: payload));
    return Service.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Service> updateService(int id, Map<String, dynamic> payload) async {
    final response = await _client.guard(() => _client.dio.put('/admin/services/$id', data: payload));
    return Service.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<Service> toggleService(int id) async {
    final response = await _client.guard(() => _client.dio.put('/admin/services/$id/toggle'));
    return Service.fromJson(Map<String, dynamic>.from(response.data['data'] as Map));
  }

  Future<void> deleteService(int id) async {
    await _client.guard(() => _client.dio.delete('/admin/services/$id'));
  }
}

