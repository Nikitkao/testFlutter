import 'package:flutter/material.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';

class KanbanHeader extends StatefulWidget {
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
  State<KanbanHeader> createState() => _KanbanHeaderState();
}

class _KanbanHeaderState extends State<KanbanHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _updateSavingAnimation();
  }

  @override
  void didUpdateWidget(covariant KanbanHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSaving != widget.isSaving) {
      _updateSavingAnimation();
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  void _updateSavingAnimation() {
    if (widget.isSaving) {
      _rotationController.repeat();
      return;
    }
    _rotationController
      ..stop()
      ..reset();
  }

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
                    fontSize: widget.compact ? 17 : 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: widget.onRefresh == null
                    ? null
                    : () => widget.onRefresh!.call(),
                icon: const Icon(Icons.refresh),
                label: Text(widget.compact ? 'Обнов.' : 'Обновить'),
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
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: widget.isSaving
                    ? RotationTransition(
                        key: const ValueKey('saving-icon'),
                        turns: _rotationController,
                        child: const Icon(
                          Icons.sync_rounded,
                          color: AppColors.accent,
                          size: 16,
                        ),
                      )
                    : const Icon(
                        key: ValueKey('idle-icon'),
                        Icons.check_circle_outline,
                        color: AppColors.accent,
                        size: 16,
                      ),
              ),
              const SizedBox(width: AppSpacing.sm - 2),
              Expanded(
                child: Text(
                  widget.statusText.isEmpty
                      ? 'Готово к работе'
                      : widget.statusText,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: widget.compact ? 12 : 14,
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
