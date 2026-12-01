import 'package:flutter/material.dart';

import 'app_snackbar.dart';

/// Convenience alias used across the app screens.
Future<void> showAppSnackBar(
  BuildContext context, {
  required String message,
  Duration? duration,
}) async {
  return showSnackBar(context, message: message, duration: duration);
}

