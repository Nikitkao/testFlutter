import 'package:flutter/material.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';

class KanbanHeader extends StatelessWidget {
  const KanbanHeader({
    super.key,
    required this.isSaving,
    required this.statusText,
    required this.onRefresh,
    required this.compact,
  });

  final bool isSaving;
  final String statusText;
  final Future<void> Function()? onRefresh;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: const BoxDecoration(
        color: AppColors.bgHeader,
        border: Border(bottom: BorderSide(color: AppColors.borderSoft)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'KPI-DRIVE Kanban',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: compact ? 17 : 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: onRefresh == null ? null : () => onRefresh!.call(),
                icon: const Icon(Icons.refresh),
                label: Text(compact ? 'Обнов.' : 'Обновить'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm - 2),
          Row(
            children: [
              Icon(
                isSaving ? Icons.sync : Icons.check_circle_outline,
                color: AppColors.accent,
                size: 16,
              ),
              const SizedBox(width: AppSpacing.sm - 2),
              Expanded(
                child: Text(
                  statusText.isEmpty ? 'Готово к работе' : statusText,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: compact ? 12 : 14,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
