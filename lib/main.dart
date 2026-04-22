import 'package:flutter/material.dart';

import 'app.dart';
import 'core/web/browser_context_menu.dart';

export 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await disableBrowserContextMenu();
  runApp(const KanbanApp());
}
