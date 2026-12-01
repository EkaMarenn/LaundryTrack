import 'package:flutter/material.dart';

/// Warna tema LaundryTrack — dominasi biru muda, biru tua, dan putih.
class AppColors {
  static const Color primary = Color(0xFF2563EB); // biru utama
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color primaryLight = Color(0xFFBFDBFE);

  static const Color secondary = Color(0xFF0EA5E9); // biru muda segar
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF8FAFC);
  static const Color surfaceHover = Color(0xFFF1F5F9);

  static const Color background = Color(0xFFFAFBFD);
  static const Color cardBackground = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  static const Color border = Color(0xFFE2E8F0);
  static const Color shadow = Color(0x1A000000);
}

enum OrderStatus {
  orderReceived,
  washing,
  drying,
  ironing,
  readyForPickup,
  completed,
}

extension OrderStatusX on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.orderReceived:
        return 'Pesanan Diterima';
      case OrderStatus.washing:
        return 'Dicuci';
      case OrderStatus.drying:
        return 'Dijemur';
      case OrderStatus.ironing:
        return 'Disetrika';
      case OrderStatus.readyForPickup:
        return 'Siap Diambil';
      case OrderStatus.completed:
        return 'Selesai';
    }
  }

  Color get color {
    switch (this) {
      case OrderStatus.orderReceived:
        return AppColors.primary;
      case OrderStatus.washing:
        return AppColors.secondary;
      case OrderStatus.drying:
        return AppColors.warning;
      case OrderStatus.ironing:
        return Color(0xFF7C3AED); // purple
      case OrderStatus.readyForPickup:
        return AppColors.success;
      case OrderStatus.completed:
        return Color(0xFF15803D);
    }
  }

  IconData get icon {
    switch (this) {
      case OrderStatus.orderReceived:
        return Icons.inbox_rounded;
      case OrderStatus.washing:
        return Icons.local_laundry_service_rounded;
      case OrderStatus.drying:
        return Icons.ac_unit_rounded;
      case OrderStatus.ironing:
        return Icons.closed_caption_rounded;
      case OrderStatus.readyForPickup:
        return Icons.check_circle_rounded;
      case OrderStatus.completed:
        return Icons.done_all_rounded;
    }
  }
}

OrderStatus parseOrderStatus(String value) {
  switch (value) {
    case 'washing':
      return OrderStatus.washing;
    case 'drying':
      return OrderStatus.drying;
    case 'ironing':
      return OrderStatus.ironing;
    case 'ready_for_pickup':
      return OrderStatus.readyForPickup;
    case 'completed':
      return OrderStatus.completed;
    default:
      return OrderStatus.orderReceived;
  }
}

