import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/kanban_task.dart';

class IndicatorsApiService {
  Future<List<KanbanTask>> fetchTasks() async {
    _ensureTokenConfigured();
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
    _ensureTokenConfigured();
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

  void _ensureTokenConfigured() {
    if (ApiConfig.token.trim().isNotEmpty) {
      return;
    }
    throw Exception(
      'Не задан KPI_BEARER_TOKEN. '
      'Запустите приложение с --dart-define=KPI_BEARER_TOKEN=<token>.',
    );
  }
}
