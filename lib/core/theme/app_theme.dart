import 'package:flutter/material.dart';

import 'app_colors.dart';

ThemeData buildAppTheme() {
  return ThemeData(
    colorScheme: const ColorScheme.dark(
      primary: AppColors.primary,
      secondary: AppColors.success,
      surface: AppColors.bgColumn,
    ),
    scaffoldBackgroundColor: AppColors.bgApp,
    useMaterial3: true,
    cardTheme: const CardThemeData(
      color: AppColors.bgCard,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.bgSnack,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(color: AppColors.textPrimary, fontSize: 14),
      actionTextColor: AppColors.accent,
      closeIconColor: AppColors.textPrimary,
    ),
  );
}
