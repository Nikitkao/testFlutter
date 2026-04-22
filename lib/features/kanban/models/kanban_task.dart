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
