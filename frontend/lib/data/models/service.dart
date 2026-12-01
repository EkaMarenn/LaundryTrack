class Service {
  const Service({
    required this.id,
    required this.name,
    this.description,
    required this.pricePerKg,
    required this.durationHours,
    required this.isAvailable,
  });

  final int id;
  final String name;
  final String? description;
  final double pricePerKg;
  final int durationHours;
  final bool isAvailable;

  factory Service.fromJson(Map<String, dynamic> json) {
    return Service(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      pricePerKg: (json['price_per_kg'] as num?)?.toDouble() ?? 0,
      durationHours: (json['duration_hours'] as num?)?.toInt() ?? 0,
      isAvailable: json['is_available'] == true,
    );
  }
}

