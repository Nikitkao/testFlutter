class ApiConfig {
  static const String token = String.fromEnvironment(
    'KPI_BEARER_TOKEN',
    defaultValue: '',
  );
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
