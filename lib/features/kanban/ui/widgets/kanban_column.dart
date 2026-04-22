import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_durations.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/dragged_task.dart';
import '../../models/folder_column.dart';
import '../../models/kanban_task.dart';
import 'drop_zone.dart';
import 'task_card.dart';

typedef TaskMoveRequest =
    Future<void> Function({
      required KanbanTask task,
      required int fromParentId,
      required int toParentId,
      required int toIndex,
    });

class KanbanColumn extends StatefulWidget {
  const KanbanColumn({
    super.key,
    required this.column,
    required this.tasks,
    required this.isSaving,
    required this.onMove,
    required this.onDragUpdateGlobal,
    required this.onDragStartGlobal,
    required this.onDragEndGlobal,
    required this.columnWidth,
    required this.compact,
  });

  final FolderColumn column;
  final List<KanbanTask> tasks;
  final bool isSaving;
  final TaskMoveRequest onMove;
  final void Function(Offset globalPosition) onDragUpdateGlobal;
  final void Function() onDragStartGlobal;
  final void Function() onDragEndGlobal;
  final double columnWidth;
  final bool compact;

  @override
  State<KanbanColumn> createState() => _KanbanColumnState();
}

class _KanbanColumnState extends State<KanbanColumn> {
  final ScrollController _columnScrollController = ScrollController();
  final GlobalKey _columnListAreaKey = GlobalKey();

  Timer? _columnDragScrollTimer;
  Offset? _lastDragGlobalPosition;

  @override
  void dispose() {
    _stopColumnAutoScroll();
    _columnScrollController.dispose();
    super.dispose();
  }

  void _onDragStarted() {
    widget.onDragStartGlobal();
    _columnDragScrollTimer ??= Timer.periodic(
      AppDurations.dragTick,
      (_) => _tickColumnAutoScroll(),
    );
  }

  void _onDragUpdate(Offset globalPosition) {
    _lastDragGlobalPosition = globalPosition;
    widget.onDragUpdateGlobal(globalPosition);
  }

  void _onDragFinished() {
    widget.onDragEndGlobal();
    _stopColumnAutoScroll();
  }

  void _stopColumnAutoScroll() {
    _lastDragGlobalPosition = null;
    _columnDragScrollTimer?.cancel();
    _columnDragScrollTimer = null;
  }

  void _tickColumnAutoScroll() {
    if (!_columnScrollController.hasClients) {
      return;
    }

    final dragGlobal = _lastDragGlobalPosition;
    final context = _columnListAreaKey.currentContext;
    if (dragGlobal == null || context == null) {
      return;
    }

    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) {
      return;
    }

    final local = box.globalToLocal(dragGlobal);
    final height = box.size.height;
    const edgeThreshold = 90.0;
    final maxStep = widget.compact ? 22.0 : 18.0;

    double delta = 0;
    if (local.dy < edgeThreshold) {
      final t = ((edgeThreshold - local.dy) / edgeThreshold).clamp(0.0, 1.0);
      delta = -maxStep * t;
    } else if (local.dy > height - edgeThreshold) {
      final t = ((local.dy - (height - edgeThreshold)) / edgeThreshold).clamp(
        0.0,
        1.0,
      );
      delta = maxStep * t;
    }

    if (delta == 0) {
      return;
    }

    final position = _columnScrollController.position;
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) {
      _columnScrollController.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.columnWidth,
      decoration: BoxDecoration(
        color: AppColors.bgColumn,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.borderStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: widget.compact ? 56 : 64,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      widget.column.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: widget.compact ? 15 : 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs - 2),
                  Text(
                    'Задач: ${widget.tasks.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md - 2),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.bgColumnInner,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: DragTarget<DraggedTask>(
                  onWillAcceptWithDetails: (_) => !widget.isSaving,
                  onAcceptWithDetails: (details) {
                    widget.onMove(
                      task: details.data.task,
                      fromParentId: details.data.parentId,
                      toParentId: widget.column.parentId,
                      toIndex: widget.tasks.length,
                    );
                  },
                  builder: (context, candidateData, rejectedData) {
                    if (widget.tasks.isEmpty) {
                      return const Center(
                        child: Text(
                          'Перетащите задачу сюда',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      );
                    }

                    final listItemCount = widget.tasks.length * 2 + 1;
                    return ListView.builder(
                      key: _columnListAreaKey,
                      controller: _columnScrollController,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      itemCount: listItemCount,
                      itemBuilder: (context, itemIndex) {
                        final isDropZone = itemIndex.isEven;
                        if (isDropZone) {
                          final toIndex = itemIndex ~/ 2;
                          return DropZone(
                            isSaving: widget.isSaving,
                            onAccept: (details) {
                              widget.onMove(
                                task: details.data.task,
                                fromParentId: details.data.parentId,
                                toParentId: widget.column.parentId,
                                toIndex: toIndex,
                              );
                            },
                          );
                        }

                        final taskIndex = (itemIndex - 1) ~/ 2;
                        final task = widget.tasks[taskIndex];
                        return Padding(
                          key: ValueKey(task.indicatorToMoId),
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          child: LongPressDraggable<DraggedTask>(
                            data: DraggedTask(
                              task: task,
                              parentId: widget.column.parentId,
                            ),
                            maxSimultaneousDrags: widget.isSaving ? 0 : 1,
                            onDragStarted: _onDragStarted,
                            onDragUpdate: (details) {
                              _onDragUpdate(details.globalPosition);
                            },
                            onDragEnd: (_) => _onDragFinished(),
                            onDragCompleted: _onDragFinished,
                            onDraggableCanceled: (velocity, offset) {
                              _onDragFinished();
                            },
                            feedback: Material(
                              color: Colors.transparent,
                              child: SizedBox(
                                width: widget.compact
                                    ? widget.columnWidth - 64
                                    : 280,
                                child: TaskCard(
                                  task: task,
                                  showGrip: false,
                                  compact: widget.compact,
                                ),
                              ),
                            ),
                            childWhenDragging: Opacity(
                              opacity: 0.35,
                              child: TaskCard(
                                task: task,
                                compact: widget.compact,
                              ),
                            ),
                            child: TaskCard(
                              task: task,
                              compact: widget.compact,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
