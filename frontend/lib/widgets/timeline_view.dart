import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../data/models/order.dart';
import '../utils/formatters.dart';

class OrderTimeline extends StatelessWidget {
  const OrderTimeline({
    super.key,
    required this.timeline,
    this.statusLabel,
  });

  final List<TimelineStep> timeline;
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < timeline.length; i++)
          TimelineRow(
            step: timeline[i],
            isLast: i == timeline.length - 1,
          ),
      ],
    );
  }
}

class TimelineRow extends StatelessWidget {
  const TimelineRow({
    super.key,
    required this.step,
    required this.isLast,
  });

  final TimelineStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final isCurrent = step.isCurrent;
    final Color color;
    final IconData icon;

    if (isCurrent) {
      color = AppColors.primary;
      icon = _currentIcon(step.status);
    } else if (step.isDone) {
      color = AppColors.success;
      icon = Icons.check_circle_rounded;
    } else {
      color = AppColors.border;
      icon = Icons.radio_button_unchecked;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Vertical line + icon
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: step.isDone ? AppColors.success.withValues(alpha: 0.6) : AppColors.border,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          step.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                            color: isCurrent || step.isDone
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                      ),
                      if (step.changedAt != null)
                        Text(
                          _shortDate(step.changedAt!),
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                    ],
                  ),
                  if (step.isCurrent)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'PADA TAHAP INI',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  if (step.notes != null && step.notes!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        step.notes!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  if (step.changedBy != null && step.changedBy!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'DIPROSES: ${step.changedBy!.toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return AppFormatters.formatTime(date);
    }
    return AppFormatters.dateOnly.format(date);
  }

  IconData _currentIcon(String status) {
    switch (status) {
      case 'washing':
        return Icons.local_laundry_service_rounded;
      case 'drying':
        return Icons.ac_unit_rounded;
      case 'ironing':
        return Icons.iron_rounded;
      case 'ready_for_pickup':
        return Icons.check_circle_rounded;
      case 'completed':
        return Icons.done_all_rounded;
      default:
        return Icons.inbox_rounded;
    }
  }
}

