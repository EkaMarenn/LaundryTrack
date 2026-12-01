import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_colors.dart';
import '../data/models/user.dart';

class AppFormatters {
  static final NumberFormat currencyIdr = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);

  static final DateFormat dateId = DateFormat('EEE, dd MMM yyyy', 'id_ID');
  static final DateFormat dateTimeField = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
  static final DateFormat dateOnly = DateFormat('dd MMM yyyy', 'id_ID');
  static final DateFormat timeOnly = DateFormat('HH:mm', 'id_ID');

  static String formatCurrency(double amount) => currencyIdr.format(amount);

  static String formatWeight(double kg) => '${kg.toStringAsFixed(kg % 1 == 0 ? 0 : 1)} kg';

  static String formatDateTime(DateTime? date) {
    if (date == null) return '-';
    return dateTimeField.format(date);
  }

  static String formatDate(DateTime? date) {
    if (date == null) return '-';
    return dateOnly.format(date);
  }

  static String formatTime(DateTime? date) {
    if (date == null) return '-';
    return timeOnly.format(date);
  }

  static String timeAgo(DateTime? date) {
    if (date == null) return '-';
    final diff = DateTime.now().difference(date);
    final hours = diff.inHours;
    if (hours < 1) {
      final mins = diff.inMinutes.round();
      return mins <= 0 ? 'baru saja' : '$mins menit lalu';
    }
    if (hours < 24) return '$hours jam lalu';
    final days = diff.inDays;
    if (days == 1) return 'kemarin';
    if (days < 7) return '$days hari lalu';
    return formatDate(date);
  }

  static String fullName(User? user) => user?.name ?? '-';

  static bool isValidEmail(String email) {
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return regex.hasMatch(email);
  }

  static Color statusColor(String status) {
    switch (status) {
      case 'washing':
        return const Color(0xFF0EA5E9);
      case 'drying':
        return const Color(0xFFF59E0B);
      case 'ironing':
        return const Color(0xFF7C3AED);
      case 'ready_for_pickup':
        return const Color(0xFF10B981);
      case 'completed':
        return const Color(0xFF15803D);
      default:
        return AppColors.primary;
    }
  }
}

