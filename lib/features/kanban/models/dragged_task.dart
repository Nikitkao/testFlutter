import 'kanban_task.dart';

class DraggedTask {
  const DraggedTask({required this.task, required this.parentId});

  final KanbanTask task;
  final int parentId;
}
