import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../controllers/kanban_board_controller.dart';
import '../models/kanban_task.dart';
import 'widgets/error_view.dart';
import 'widgets/kanban_column.dart';
import 'widgets/kanban_header.dart';

class KanbanBoardPage extends StatefulWidget {
  const KanbanBoardPage({super.key});

  @override
  State<KanbanBoardPage> createState() => _KanbanBoardPageState();
}

class _KanbanBoardPageState extends State<KanbanBoardPage> {
  final ScrollController _boardScrollController = ScrollController();
  late final KanbanBoardController _controller;

  Timer? _dragScrollTimer;
  Offset? _lastDragGlobalPosition;

  @override
  void initState() {
    super.initState();
    _controller = KanbanBoardController()..loadBoard();
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _boardScrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onMoveTask({
    required KanbanTask task,
    required int fromParentId,
    required int toParentId,
    required int toIndex,
  }) async {
    final message = await _controller.moveTask(
      task: task,
      fromParentId: fromParentId,
      toParentId: toParentId,
      toIndex: toIndex,
    );
    if (message != null) {
      _showSnack(message);
    }
  }

  void _autoScrollDuringDrag(Offset globalPosition) {
    _lastDragGlobalPosition = globalPosition;
    _dragScrollTimer ??= Timer.periodic(
      AppDurations.dragTick,
      (_) => _tickAutoScroll(),
    );
  }

  void _startAutoScroll() {
    _dragScrollTimer ??= Timer.periodic(
      AppDurations.dragTick,
      (_) => _tickAutoScroll(),
    );
  }

  void _stopAutoScroll() {
    _lastDragGlobalPosition = null;
    _dragScrollTimer?.cancel();
    _dragScrollTimer = null;
  }

  void _tickAutoScroll() {
    final globalPosition = _lastDragGlobalPosition;
    if (globalPosition == null || !_boardScrollController.hasClients) {
      return;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final edgeThreshold = screenWidth < 700 ? 80.0 : 120.0;
    const maxStep = 30.0;

    double delta = 0;
    if (globalPosition.dx < edgeThreshold) {
      final t = ((edgeThreshold - globalPosition.dx) / edgeThreshold).clamp(
        0.0,
        1.0,
      );
      delta = -maxStep * t;
    } else if (globalPosition.dx > screenWidth - edgeThreshold) {
      final t =
          ((globalPosition.dx - (screenWidth - edgeThreshold)) / edgeThreshold)
              .clamp(0.0, 1.0);
      delta = maxStep * t;
    }

    if (delta == 0) {
      return;
    }

    final position = _boardScrollController.position;
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) {
      _boardScrollController.jumpTo(target);
    }
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.bgSnack,
        showCloseIcon: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isMobile = constraints.maxWidth < 700;
                      final horizontalPadding = isMobile
                          ? AppSpacing.sm
                          : AppSpacing.lg;
                      final verticalPadding = isMobile
                          ? AppSpacing.md
                          : AppSpacing.lg;
                      final separatorWidth = isMobile
                          ? AppSpacing.sm
                          : AppSpacing.md;
                      final columnWidth = isMobile
                          ? (constraints.maxWidth - horizontalPadding * 2)
                                .clamp(260.0, 380.0)
                          : 330.0;

                      return Column(
                        children: [
                          KanbanHeader(
                            isSaving: _controller.isSaving,
                            statusText: _controller.syncText,
                            onRefresh: _controller.isSaving
                                ? null
                                : _controller.loadBoard,
                            compact: isMobile,
                          ),
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                if (_controller.isLoading) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                if (_controller.errorText != null) {
                                  return ErrorView(
                                    message: _controller.errorText!,
                                    onRetry: _controller.loadBoard,
                                  );
                                }

                                return ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  controller: _boardScrollController,
                                  cacheExtent: isMobile ? 900 : 1400,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                    vertical: verticalPadding,
                                  ),
                                  itemBuilder: (context, index) {
                                    final column = _controller.columns[index];
                                    final tasks =
                                        _controller.tasksByFolder[column
                                            .parentId] ??
                                        [];

                                    return RepaintBoundary(
                                      child: KanbanColumn(
                                        column: column,
                                        tasks: tasks,
                                        isSaving: _controller.isSaving,
                                        onMove: _onMoveTask,
                                        onDragUpdateGlobal:
                                            _autoScrollDuringDrag,
                                        onDragStartGlobal: _startAutoScroll,
                                        onDragEndGlobal: _stopAutoScroll,
                                        columnWidth: columnWidth,
                                        compact: isMobile,
                                      ),
                                    );
                                  },
                                  separatorBuilder: (context, separatorIndex) =>
                                      SizedBox(width: separatorWidth),
                                  itemCount: _controller.columns.length,
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
