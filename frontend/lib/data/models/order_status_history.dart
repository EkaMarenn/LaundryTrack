class OrderStatusHistory {
  const OrderStatusHistory({
    required this.id,
    required this.status,
    required this.statusLabel,
    this.notes,
    this.changedBy,
    this.createdAt,
  });

  final int id;
  final String status;
  final String statusLabel;
  final String? notes;
  final String? changedBy;
  final DateTime? createdAt;

  factory OrderStatusHistory.fromJson(Map<String, dynamic> json) {
    return OrderStatusHistory(
      id: (json['id'] as num).toInt(),
      status: json['status'] as String? ?? '',
      statusLabel: json['status_label'] as String? ?? '',
      notes: json['notes'] as String?,
      changedBy: json['changed_by'] as String?,
      createdAt: _parseDate(json['created_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value)?.toLocal();
    return null;
  }
}

