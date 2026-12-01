class OrderDetail {
  const OrderDetail({
    required this.id,
    required this.itemName,
    required this.quantity,
    required this.weightKg,
    required this.pricePerKg,
    required this.subtotal,
  });

  final int id;
  final String itemName;
  final int quantity;
  final double weightKg;
  final double pricePerKg;
  final double subtotal;

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    return OrderDetail(
      id: (json['id'] as num).toInt(),
      itemName: json['item_name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 0,
      pricePerKg: (json['price_per_kg'] as num?)?.toDouble() ?? 0,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
    );
  }
}

