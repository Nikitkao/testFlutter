import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/folder_column.dart';
import '../models/kanban_task.dart';
import '../services/indicators_api_service.dart';

class KanbanBoardController extends ChangeNotifier {
  static const int _saveConcurrency = 4;

  KanbanBoardController({IndicatorsApiService? apiService})
    : _apiService = apiService ?? IndicatorsApiService();

  final IndicatorsApiService _apiService;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorText;
  String _syncText = '';
  List<FolderColumn> _columns = [];
  Map<int, List<KanbanTask>> _tasksByFolder = {};

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorText => _errorText;
  String get syncText => _syncText;
  List<FolderColumn> get columns => _columns;
  Map<int, List<KanbanTask>> get tasksByFolder => _tasksByFolder;

  Future<void> loadBoard() async {
    _isLoading = true;
    _errorText = null;
    notifyListeners();

    try {
      final tasks = await _apiService.fetchTasks();
      final grouped = _groupTasks(tasks);
      final sortedParentIds = grouped.keys.toList()..sort();
      final namesByTaskId = <int, String>{
        for (final task in tasks) task.indicatorToMoId: task.name,
      };

      _columns = List.generate(sortedParentIds.length, (index) {
        final parentId = sortedParentIds[index];
        final inferredName = namesByTaskId[parentId]?.trim() ?? '';
        final label = inferredName.isEmpty
            ? 'Папка ${index + 1}'
            : inferredName;
        return FolderColumn(parentId: parentId, label: label);
      });
      _tasksByFolder = grouped;
      _syncText = 'Данные загружены';
    } catch (error) {
      _errorText = error.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> moveTask({
    required KanbanTask task,
    required int fromParentId,
    required int toParentId,
    required int toIndex,
  }) async {
    if (_isSaving) {
      return 'Подождите, предыдущее изменение еще сохраняется.';
    }

    final sourceList = _tasksByFolder[fromParentId];
    final destinationList = _tasksByFolder[toParentId];
    if (sourceList == null || destinationList == null) {
      return 'Нельзя переместить задачу: колонка не найдена.';
    }

    final sourceIndex = sourceList.indexWhere(
      (item) => item.indicatorToMoId == task.indicatorToMoId,
    );
    if (sourceIndex < 0) {
      return 'Нельзя переместить задачу: карточка не найдена.';
    }

    final clampedIndex = min(max(toIndex, 0), destinationList.length);
    final noChanges = fromParentId == toParentId && sourceIndex == clampedIndex;
    if (noChanges) {
      return null;
    }

    final previousState = _cloneBoard(_tasksByFolder);
    _isSaving = true;
    _syncText = 'Сохраняем изменения...';
    _applyLocalMove(
      task: task,
      fromParentId: fromParentId,
      toParentId: toParentId,
      toIndex: clampedIndex,
    );
    notifyListeners();

    try {
      await _persistChangedTasks(previousState, _tasksByFolder);
      _syncText = 'Изменения сохранены';
      return null;
    } catch (error) {
      _tasksByFolder = previousState;
      _syncText = 'Ошибка сохранения';
      return 'Не удалось сохранить. Состояние восстановлено.\n$error';
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Map<int, List<KanbanTask>> _groupTasks(List<KanbanTask> tasks) {
    final grouped = <int, List<KanbanTask>>{};
    for (final task in tasks) {
      grouped.putIfAbsent(task.parentId, () => []);
      grouped[task.parentId]!.add(task);
    }
    for (final entry in grouped.entries) {
      entry.value.sort((a, b) => a.order.compareTo(b.order));
    }
    return grouped;
  }

  Map<int, List<KanbanTask>> _cloneBoard(Map<int, List<KanbanTask>> source) {
    final clone = <int, List<KanbanTask>>{};
    for (final entry in source.entries) {
      clone[entry.key] = entry.value
          .map(
            (task) => task.copyWith(parentId: task.parentId, order: task.order),
          )
          .toList();
    }
    return clone;
  }

  void _applyLocalMove({
    required KanbanTask task,
    required int fromParentId,
    required int toParentId,
    required int toIndex,
  }) {
    final sourceList = _tasksByFolder[fromParentId]!;
    final destinationList = _tasksByFolder[toParentId]!;
    final removedIndex = sourceList.indexWhere(
      (element) => element.indicatorToMoId == task.indicatorToMoId,
    );
    if (removedIndex < 0) {
      return;
    }

    final removed = sourceList.removeAt(removedIndex);
    var targetIndex = toIndex;
    if (fromParentId == toParentId && removedIndex < toIndex) {
      targetIndex -= 1;
    }

    destinationList.insert(
      min(max(targetIndex, 0), destinationList.length),
      removed.copyWith(parentId: toParentId),
    );

    _recalculateOrder(sourceList);
    if (fromParentId != toParentId) {
      _recalculateOrder(destinationList);
    }
  }

  void _recalculateOrder(List<KanbanTask> list) {
    for (var index = 0; index < list.length; index++) {
      final task = list[index];
      list[index] = task.copyWith(order: index + 1);
    }
  }

  Future<void> _persistChangedTasks(
    Map<int, List<KanbanTask>> previousState,
    Map<int, List<KanbanTask>> nextState,
  ) async {
    final previousById = _indexByTaskId(previousState);
    final nextById = _indexByTaskId(nextState);
    final jobs = <Future<void> Function()>[];

    for (final entry in nextById.entries) {
      final current = entry.value;
      final previous = previousById[entry.key];
      if (previous == null) {
        continue;
      }

      final parentChanged = previous.parentId != current.parentId;
      final orderChanged = previous.order != current.order;
      if (!parentChanged && !orderChanged) {
        continue;
      }

      jobs.add(() async {
        // Keep per-task field updates ordered for backend consistency.
        if (parentChanged) {
          await _apiService.saveTaskField(
            indicatorToMoId: current.indicatorToMoId,
            fieldName: 'parent_id',
            fieldValue: current.parentId.toString(),
          );
        }
        if (orderChanged) {
          await _apiService.saveTaskField(
            indicatorToMoId: current.indicatorToMoId,
            fieldName: 'order',
            fieldValue: current.order.toString(),
          );
        }
      });
    }

    await _runWithConcurrencyLimit(jobs: jobs, concurrency: _saveConcurrency);
  }

  Future<void> _runWithConcurrencyLimit({
    required List<Future<void> Function()> jobs,
    required int concurrency,
  }) async {
    if (jobs.isEmpty) {
      return;
    }

    final workerCount = min(concurrency, jobs.length);
    var cursor = 0;

    Future<void> worker() async {
      while (cursor < jobs.length) {
        final currentIndex = cursor;
        cursor += 1;
        await jobs[currentIndex]();
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
  }

  Map<int, KanbanTask> _indexByTaskId(Map<int, List<KanbanTask>> board) {
    final indexed = <int, KanbanTask>{};
    for (final tasks in board.values) {
      for (final task in tasks) {
        indexed[task.indicatorToMoId] = task;
      }
    }
    return indexed;
  }
}
