# testflutter

Kanban-доска для задач KPI-Drive на Flutter.

## Запуск

Токен API не хранится в репозитории. Передай его через `--dart-define`.

Пример запуска в Chrome для локального теста:

```bash
flutter run -d chrome \
  --dart-define=KPI_BEARER_TOKEN=your_token_here \
  --web-browser-flag "--disable-web-security" \
  --web-browser-flag "--user-data-dir=/tmp/flutter_chrome_dev_single"
```

Пример обычного запуска (без web-флагов):

```bash
flutter run --dart-define=KPI_BEARER_TOKEN=your_token_here
```

Если токен не передан, приложение покажет понятную ошибку конфигурации.
