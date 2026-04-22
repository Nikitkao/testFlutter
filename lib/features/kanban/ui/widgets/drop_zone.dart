import 'package:flutter/material.dart';

import '../../../../core/constants/app_durations.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/dragged_task.dart';

class DropZone extends StatelessWidget {
  const DropZone({super.key, required this.isSaving, required this.onAccept});

  final bool isSaving;
  final void Function(DragTargetDetails<DraggedTask>) onAccept;

  @override
  Widget build(BuildContext context) {
    return DragTarget<DraggedTask>(
      onWillAcceptWithDetails: (_) => !isSaving,
      onAcceptWithDetails: onAccept,
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: AppDurations.fast,
          height: isHovering ? 26 : 10,
          margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs - 2),
          decoration: BoxDecoration(
            color: isHovering ? AppColors.dropHover : AppColors.dropIdle,
            borderRadius: BorderRadius.circular(AppRadii.sm),
          ),
        );
      },
    );
  }
}
