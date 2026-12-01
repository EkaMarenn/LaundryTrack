import 'package:flutter/material.dart';
import '../config/app_colors.dart';

/// Show a snack bar with optional action.
Future<void> showSnackBar(
  BuildContext context, {
  required String message,
  Duration? duration,
  String? actionLabel,
  VoidCallback? onAction,
}) async {
  final scaffold = ScaffoldMessenger.of(context);

  final timer = Duration(seconds: 3);

  // Use ScaffoldMessenger.showSnackBar for immediate display; our wrapper adds an optional action.
  scaffold.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.surface, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
      action: actionLabel != null && onAction != null
          ? SnackBarAction(label: actionLabel, onPressed: onAction)
          : null,
      duration: duration ?? timer,
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
