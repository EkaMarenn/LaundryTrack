import 'order_detail.dart';
import 'order_status_history.dart';
import 'service.dart';
import 'user.dart';

class Order {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.statusLabel,
    required this.currentStep,
    required this.weightKg,
    this.notes,
    this.totalPrice,
    this.paymentMethod,
    this.paymentChannel,
    this.paymentStatus = 'unpaid',
    this.paidAt,
    this.verifiedAt,
    this.verifiedByName,
    this.weightLockedAt,
    this.confirmedAt,
    this.confirmedByName,
    this.estimatedCompletionAt,
    this.createdAt,
    this.updatedAt,
    this.service,
    this.user,
    this.details = const [],
    this.statusHistories = const [],
  });

  final int id;
  final String orderNumber;
  final String status;
  final String statusLabel;
  final int currentStep;
  final double weightKg;
  final String? notes;
  final double? totalPrice;
  final String? paymentMethod;
  final String? paymentChannel;
  final String paymentStatus;
  final DateTime? paidAt;
  final DateTime? verifiedAt;
  final String? verifiedByName;
  final DateTime? weightLockedAt;
  final DateTime? confirmedAt;
  final String? confirmedByName;
  final DateTime? estimatedCompletionAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Service? service;
  final User? user;
  final List<OrderDetail> details;
  final List<OrderStatusHistory> statusHistories;

  bool get isCompleted => status == 'completed';
  bool get isActive => !isCompleted;
  bool get hasWeight => weightKg > 0;
  bool get isPaid => paymentStatus == 'verified' || paymentStatus == 'paid';
  bool get isPaymentPending => paymentStatus == 'paid_pending';
  bool get isVerified => paymentStatus == 'verified' || paymentStatus == 'paid';
  bool get isWeightLocked => weightLockedAt != null;
  bool get isConfirmed => confirmedAt != null;
  bool get isReadyOrBeyond => status == 'ready_for_pickup' || status == 'completed';
  bool get canPay => isReadyOrBeyond && isWeightLocked && (totalPrice ?? 0) > 0;
  bool get isReadyForPickup => status == 'ready_for_pickup';

  String get paymentMethodLabel {
    switch (paymentMethod) {
      case 'cash':
        return 'Cash';
      case 'transfer':
        final channel = paymentChannelLabel;
        return channel != null ? 'Transfer $channel' : 'Transfer';
      default:
        return 'Belum dipilih';
    }
  }

  String? get paymentChannelLabel {
    switch (paymentChannel) {
      case 'bca': return 'BCA';
      case 'bni': return 'BNI';
      case 'bri': return 'BRI';
      case 'mandiri': return 'Mandiri';
      case 'bsi': return 'BSI';
      case 'gopay': return 'GoPay';
      case 'ovo': return 'OVO';
      case 'dana': return 'DANA';
      case 'shopeepay': return 'ShopeePay';
      default: return paymentChannel;
    }
  }

  bool get isTransfer => paymentMethod == 'transfer';

  String get paymentStatusLabel {
    switch (paymentStatus) {
      case 'paid_pending':
        return 'Sudah Dibayar \u2022 Menunggu Verifikasi';
      case 'verified':
      case 'paid':
        return 'Lunas \u2022 Terverifikasi';
      default:
        return 'Belum Dibayar';
    }
  }

  String get serviceName => service?.name ?? '-';

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: (json['id'] as num).toInt(),
      orderNumber: json['order_number'] as String? ?? '',
      status: json['status'] as String? ?? 'order_received',
      statusLabel: json['status_label'] as String? ?? '',
      currentStep: (json['current_step'] as num?)?.toInt() ?? 1,
      weightKg: (json['weight_kg'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String?,
      totalPrice: (json['total_price'] as num?)?.toDouble(),
      paymentMethod: json['payment_method'] as String?,
      paymentChannel: json['payment_channel'] as String?,
      paymentStatus: json['payment_status'] as String? ?? 'unpaid',
      paidAt: _parseDate(json['paid_at']),
      verifiedAt: _parseDate(json['verified_at']),
      verifiedByName: (json['verified_by'] is Map) ? (json['verified_by']['name'] as String?) : null,
      weightLockedAt: _parseDate(json['weight_locked_at']),
      confirmedAt: _parseDate(json['confirmed_at']),
      confirmedByName: (json['confirmed_by'] is Map) ? (json['confirmed_by']['name'] as String?) : null,
      estimatedCompletionAt: _parseDate(json['estimated_completion_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      service: json['service'] is Map
          ? Service.fromJson(Map<String, dynamic>.from(json['service'] as Map))
          : null,
      user: json['user'] is Map
          ? User.fromJson(Map<String, dynamic>.from(json['user'] as Map))
          : null,
      details: (json['details'] as List<dynamic>? ?? [])
          .map((e) => OrderDetail.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      statusHistories: (json['status_histories'] as List<dynamic>? ?? [])
          .map((e) => OrderStatusHistory.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value)?.toLocal();
    return null;
  }
}

class OrderPage {
  const OrderPage({
    required this.items,
    required this.total,
    required this.currentPage,
    required this.lastPage,
  });

  final List<Order> items;
  final int total;
  final int currentPage;
  final int lastPage;

  factory OrderPage.fromJson(Map<String, dynamic> json) {
    final meta = Map<String, dynamic>.from(json['meta'] ?? {});
    return OrderPage(
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => Order.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: (meta['total'] as num?)?.toInt() ?? 0,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
    );
  }
}

class TimelineStep {
  const TimelineStep({
    required this.status,
    required this.label,
    required this.isCurrent,
    required this.isDone,
    this.changedAt,
    this.notes,
    this.changedBy,
  });

  final String status;
  final String label;
  final bool isCurrent;
  final bool isDone;
  final DateTime? changedAt;
  final String? notes;
  final String? changedBy;

  factory TimelineStep.fromJson(Map<String, dynamic> json) {
    return TimelineStep(
      status: json['status'] as String? ?? '',
      label: json['label'] as String? ?? '',
      isCurrent: json['is_current'] == true,
      isDone: json['is_done'] == true,
      changedAt: _parseDate(json['changed_at']),
      notes: json['notes'] as String?,
      changedBy: json['changed_by'] as String?,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value)?.toLocal();
    return null;
  }
}

class TrackingData {
  const TrackingData({required this.order, required this.timeline});

  final Order order;
  final List<TimelineStep> timeline;

  factory TrackingData.fromJson(Map<String, dynamic> json) {
    return TrackingData(
      order: Order.fromJson(Map<String, dynamic>.from(json['order'] as Map)),
      timeline: (json['timeline'] as List<dynamic>? ?? [])
          .map((e) => TimelineStep.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

