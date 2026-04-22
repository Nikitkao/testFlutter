import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const KanbanApp());
}

class KanbanApp extends StatelessWidget {
  const KanbanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'KPI Drive Kanban',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0057B7),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F7FC),
        useMaterial3: true,
      ),
      home: const KanbanBoardPage(),
    );
  }
}

class KanbanTask {
  KanbanTask({
    required this.indicatorToMoId,
    required this.parentId,
    required this.name,
    required this.order,
  });

  factory KanbanTask.fromMap(Map<String, dynamic> map) {
    return KanbanTask(
      indicatorToMoId: _toInt(map['indicator_to_mo_id']),
      parentId: _toInt(map['parent_id']),
      name: (map['name'] ?? '').toString().trim(),
      order: _toInt(map['order']),
    );
  }

  final int indicatorToMoId;
  final int parentId;
  final String name;
  final int order;

  KanbanTask copyWith({int? parentId, int? order}) {
    return KanbanTask(
      indicatorToMoId: indicatorToMoId,
      parentId: parentId ?? this.parentId,
      name: name,
      order: order ?? this.order,
    );
  }
}

class FolderColumn {
  FolderColumn({required this.parentId, required this.label});

  final int parentId;
  final String label;
}

class ApiConfig {
  static const String token = '5c3964b8e3ee4755f2cc0febb851e2f8';
  static const String baseUrl = 'https://api.dev.kpi-drive.ru';

  static const String fetchPeriodStart = '2026-04-01';
  static const String fetchPeriodEnd = '2026-04-30';
  static const String fetchPeriodKey = 'month';
  static const String requestedMoId = '42';
  static const String behaviourKey = 'task,kpi_task';
  static const String withResult = 'false';
  static const String responseFields =
      'name,indicator_to_mo_id,parent_id,order';
  static const String authUserId = '40';

  static const String savePeriodStart = fetchPeriodStart;
  static const String savePeriodEnd = fetchPeriodEnd;
  static const String savePeriodKey = fetchPeriodKey;
}

class IndicatorsApi {
  Future<List<KanbanTask>> fetchTasks() async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/_api/indicators/get_mo_indicators',
    );
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer ${ApiConfig.token}'
      ..fields.addAll({
        'period_start': ApiConfig.fetchPeriodStart,
        'period_end': ApiConfig.fetchPeriodEnd,
        'period_key': ApiConfig.fetchPeriodKey,
        'requested_mo_id': ApiConfig.requestedMoId,
        'behaviour_key': ApiConfig.behaviourKey,
        'with_result': ApiConfig.withResult,
        'response_fields': ApiConfig.responseFields,
        'auth_user_id': ApiConfig.authUserId,
      });

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    final payload = _decodePayload(response);
    final taskMaps = _extractTaskMaps(payload);

    final tasks = taskMaps
        .map(KanbanTask.fromMap)
        .where((task) => task.indicatorToMoId > 0 && task.parentId > 0)
        .toList();

    if (tasks.isEmpty) {
      throw const FormatException(
        'Сервер не вернул задач. Проверьте параметры запроса.',
      );
    }

    return tasks;
  }

  Future<void> saveTaskField({
    required int indicatorToMoId,
    required String fieldName,
    required String fieldValue,
  }) async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/_api/indicators/save_indicator_instance_field',
    );
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer ${ApiConfig.token}'
      ..fields.addAll({
        'period_start': ApiConfig.savePeriodStart,
        'period_end': ApiConfig.savePeriodEnd,
        'period_key': ApiConfig.savePeriodKey,
        'indicator_to_mo_id': indicatorToMoId.toString(),
        'field_name': fieldName,
        'field_value': fieldValue,
        'auth_user_id': ApiConfig.authUserId,
      });

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    _decodePayload(response);
  }

  dynamic _decodePayload(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        _extractApiMessage(decoded) ?? 'Ошибка сети (${response.statusCode}).',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return decoded;
    }

    final statusValue = decoded['status'] ?? decoded['STATUS'];
    final hasStatus = statusValue != null;
    final statusString = statusValue?.toString().toLowerCase();
    final bool statusError =
        hasStatus &&
        statusString != 'ok' &&
        statusString != 'success' &&
        statusString != 'true';
    if (statusError) {
      throw Exception(_extractApiMessage(decoded) ?? 'Сервер вернул ошибку.');
    }

    return decoded;
  }

  String? _extractApiMessage(dynamic decoded) {
    if (decoded is! Map<String, dynamic>) {
      return null;
    }

    final messages = decoded['MESSAGES'];
    if (messages is Map<String, dynamic>) {
      final error = messages['error']?.toString().trim();
      if (error != null && error.isNotEmpty && error.toLowerCase() != 'null') {
        return error;
      }
    }

    final message = decoded['message']?.toString().trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }
    return null;
  }

  List<Map<String, dynamic>> _extractTaskMaps(dynamic payload) {
    final found = <Map<String, dynamic>>[];

    void walk(dynamic value) {
      if (value is Map<String, dynamic>) {
        final hasTaskShape =
            value.containsKey('indicator_to_mo_id') &&
            value.containsKey('parent_id') &&
            value.containsKey('name');
        if (hasTaskShape) {
          found.add(value);
        }
        for (final nested in value.values) {
          walk(nested);
        }
      } else if (value is List) {
        for (final nested in value) {
          walk(nested);
        }
      }
    }

    walk(payload);
    return found;
  }
}

class KanbanBoardPage extends StatefulWidget {
  const KanbanBoardPage({super.key});

  @override
  State<KanbanBoardPage> createState() => _KanbanBoardPageState();
}

class _KanbanBoardPageState extends State<KanbanBoardPage> {
  final IndicatorsApi _api = IndicatorsApi();
  final ScrollController _boardScrollController = ScrollController();
  Timer? _dragScrollTimer;
  Offset? _lastDragGlobalPosition;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorText;
  String _syncText = '';

  List<FolderColumn> _columns = [];
  Map<int, List<KanbanTask>> _tasksByFolder = {};

  @override
  void initState() {
    super.initState();
    _loadBoard();
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _boardScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadBoard() async {
    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      final tasks = await _api.fetchTasks();
      final grouped = _groupTasks(tasks);
      final columns = grouped.keys.toList()..sort();
      final namedColumns = <FolderColumn>[];
      for (var index = 0; index < columns.length; index++) {
        namedColumns.add(
          FolderColumn(parentId: columns[index], label: 'Папка ${index + 1}'),
        );
      }

      setState(() {
        _columns = namedColumns;
        _tasksByFolder = grouped;
        _isLoading = false;
        _syncText = 'Данные загружены';
      });
    } catch (error) {
      setState(() {
        _isLoading = false;
        _errorText = error.toString();
      });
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

  Future<void> _onMoveTask({
    required KanbanTask task,
    required int fromParentId,
    required int toParentId,
    required int toIndex,
  }) async {
    if (_isSaving) {
      _showSnack('Подождите, предыдущее изменение еще сохраняется.');
      return;
    }

    final sourceList = _tasksByFolder[fromParentId];
    final destinationList = _tasksByFolder[toParentId];
    if (sourceList == null || destinationList == null) {
      _showSnack('Нельзя переместить задачу: колонка не найдена.');
      return;
    }

    final sourceIndex = sourceList.indexWhere(
      (item) => item.indicatorToMoId == task.indicatorToMoId,
    );
    if (sourceIndex < 0) {
      _showSnack('Нельзя переместить задачу: карточка не найдена.');
      return;
    }

    final clampedIndex = min(max(toIndex, 0), destinationList.length);
    final noChanges = fromParentId == toParentId && sourceIndex == clampedIndex;
    if (noChanges) {
      return;
    }

    final previousState = _cloneBoard(_tasksByFolder);
    setState(() {
      _isSaving = true;
      _syncText = 'Сохраняем изменения...';
      _applyLocalMove(
        task: task,
        fromParentId: fromParentId,
        toParentId: toParentId,
        toIndex: clampedIndex,
      );
    });

    try {
      await _persistChangedTasks(previousState, _tasksByFolder);
      setState(() {
        _syncText = 'Изменения сохранены';
      });
    } catch (error) {
      setState(() {
        _tasksByFolder = previousState;
        _syncText = 'Ошибка сохранения';
      });
      _showSnack('Не удалось сохранить. Состояние восстановлено.\n$error');
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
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

    for (final entry in nextById.entries) {
      final current = entry.value;
      final previous = previousById[entry.key];

      if (previous == null) {
        continue;
      }

      if (previous.parentId != current.parentId) {
        await _api.saveTaskField(
          indicatorToMoId: current.indicatorToMoId,
          fieldName: 'parent_id',
          fieldValue: current.parentId.toString(),
        );
      }

      if (previous.order != current.order) {
        await _api.saveTaskField(
          indicatorToMoId: current.indicatorToMoId,
          fieldName: 'order',
          fieldValue: current.order.toString(),
        );
      }
    }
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

  void _autoScrollDuringDrag(Offset globalPosition) {
    _lastDragGlobalPosition = globalPosition;
    _dragScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _tickAutoScroll(),
    );
  }

  void _startAutoScroll() {
    _dragScrollTimer ??= Timer.periodic(
      const Duration(milliseconds: 16),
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
    if (globalPosition == null) {
      return;
    }
    if (!_boardScrollController.hasClients) {
      return;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    const edgeThreshold = 120.0;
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
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              isSaving: _isSaving,
              statusText: _syncText,
              onRefresh: _isSaving ? null : _loadBoard,
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  if (_isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (_errorText != null) {
                    return _ErrorView(
                      message: _errorText!,
                      onRetry: _loadBoard,
                    );
                  }
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    controller: _boardScrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemBuilder: (context, index) {
                      final column = _columns[index];
                      final tasks = _tasksByFolder[column.parentId] ?? [];
                      return _KanbanColumn(
                        column: column,
                        tasks: tasks,
                        isSaving: _isSaving,
                        onMove: _onMoveTask,
                        onDragUpdateGlobal: _autoScrollDuringDrag,
                        onDragStartGlobal: _startAutoScroll,
                        onDragEndGlobal: _stopAutoScroll,
                      );
                    },
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemCount: _columns.length,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.isSaving,
    required this.statusText,
    required this.onRefresh,
  });

  final bool isSaving;
  final String statusText;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0057B7), Color(0xFF2E87F8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'KPI-DRIVE Kanban',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: onRefresh == null ? null : () => onRefresh!.call(),
                icon: const Icon(Icons.refresh),
                label: const Text('Обновить'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                isSaving ? Icons.sync : Icons.check_circle_outline,
                color: Colors.white,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  statusText.isEmpty ? 'Готово к работе' : statusText,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KanbanColumn extends StatefulWidget {
  const _KanbanColumn({
    required this.column,
    required this.tasks,
    required this.isSaving,
    required this.onMove,
    required this.onDragUpdateGlobal,
    required this.onDragStartGlobal,
    required this.onDragEndGlobal,
  });

  final FolderColumn column;
  final List<KanbanTask> tasks;
  final bool isSaving;
  final Future<void> Function({
    required KanbanTask task,
    required int fromParentId,
    required int toParentId,
    required int toIndex,
  })
  onMove;
  final void Function(Offset globalPosition) onDragUpdateGlobal;
  final void Function() onDragStartGlobal;
  final void Function() onDragEndGlobal;

  @override
  State<_KanbanColumn> createState() => _KanbanColumnState();
}

class _KanbanColumnState extends State<_KanbanColumn> {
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
      const Duration(milliseconds: 16),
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
    const maxStep = 18.0;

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
      width: 330,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD9E3F7)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1200377D),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.column.label,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              'ID папки: ${widget.column.parentId}',
              style: TextStyle(fontSize: 12, color: Colors.blueGrey.shade600),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DragTarget<_DraggedTask>(
                  onWillAcceptWithDetails: (_) => !widget.isSaving,
                  onAcceptWithDetails: (details) {
                    widget.onMove(
                      task: details.data.task,
                      fromParentId: details.data.parentId,
                      toParentId: widget.column.parentId,
                      toIndex: widget.tasks.length,
                    );
                  },
                  builder: (context, _, _) {
                    if (widget.tasks.isEmpty) {
                      return const Center(
                        child: Text(
                          'Перетащите задачу сюда',
                          style: TextStyle(color: Colors.blueGrey),
                        ),
                      );
                    }

                    return ListView(
                      key: _columnListAreaKey,
                      controller: _columnScrollController,
                      padding: const EdgeInsets.all(8),
                      children: [
                        for (
                          var index = 0;
                          index < widget.tasks.length;
                          index++
                        ) ...[
                          _DropZone(
                            isSaving: widget.isSaving,
                            onAccept: (details) {
                              widget.onMove(
                                task: details.data.task,
                                fromParentId: details.data.parentId,
                                toParentId: widget.column.parentId,
                                toIndex: index,
                              );
                            },
                          ),
                          Padding(
                            key: ValueKey(widget.tasks[index].indicatorToMoId),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: LongPressDraggable<_DraggedTask>(
                              data: _DraggedTask(
                                task: widget.tasks[index],
                                parentId: widget.column.parentId,
                              ),
                              maxSimultaneousDrags: widget.isSaving ? 0 : 1,
                              onDragStarted: _onDragStarted,
                              onDragUpdate: (details) {
                                _onDragUpdate(details.globalPosition);
                              },
                              onDragEnd: (_) => _onDragFinished(),
                              onDragCompleted: _onDragFinished,
                              onDraggableCanceled: (velocity, offset) =>
                                  _onDragFinished(),
                              feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(
                                  width: 280,
                                  child: _TaskCard(
                                    task: widget.tasks[index],
                                    showGrip: false,
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: _TaskCard(task: widget.tasks[index]),
                              ),
                              child: _TaskCard(task: widget.tasks[index]),
                            ),
                          ),
                        ],
                        _DropZone(
                          isSaving: widget.isSaving,
                          onAccept: (details) {
                            widget.onMove(
                              task: details.data.task,
                              fromParentId: details.data.parentId,
                              toParentId: widget.column.parentId,
                              toIndex: widget.tasks.length,
                            );
                          },
                        ),
                      ],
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

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, this.showGrip = true});

  final KanbanTask task;
  final bool showGrip;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2EAFB)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            if (showGrip) ...[
              const Icon(Icons.drag_indicator, color: Color(0xFF5B7BC5)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.name.isEmpty ? 'Без названия' : task.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ID: ${task.indicatorToMoId}   Порядок: ${task.order}',
                    style: TextStyle(
                      color: Colors.blueGrey.shade600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({required this.isSaving, required this.onAccept});

  final bool isSaving;
  final void Function(DragTargetDetails<_DraggedTask>) onAccept;

  @override
  Widget build(BuildContext context) {
    return DragTarget<_DraggedTask>(
      onWillAcceptWithDetails: (_) => !isSaving,
      onAcceptWithDetails: onAccept,
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: isHovering ? 26 : 10,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isHovering
                ? const Color(0x552E87F8)
                : const Color(0x112E87F8),
            borderRadius: BorderRadius.circular(8),
          ),
        );
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 32, color: Colors.red),
                const SizedBox(height: 12),
                const Text(
                  'Не удалось загрузить задачи',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => onRetry(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Повторить'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DraggedTask {
  const _DraggedTask({required this.task, required this.parentId});

  final KanbanTask task;
  final int parentId;
}

int _toInt(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is double) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? 0;
  }
  return 0;
}
