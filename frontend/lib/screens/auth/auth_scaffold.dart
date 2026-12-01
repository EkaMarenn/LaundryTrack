import 'package:flutter/material.dart';

import '../../config/app_colors.dart';

/// Base screen for auth flows (login, register).
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: child,
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.small = false});

  final bool small;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: EdgeInsets.all(small ? 8 : 10),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.local_laundry_service_rounded,
            color: AppColors.surface,
            size: small ? 22 : 28,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'LaundryTrack',
          style: TextStyle(
            fontSize: small ? 20 : 26,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryDark,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}

