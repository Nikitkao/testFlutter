import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/kanban/ui/kanban_board_page.dart';

class KanbanApp extends StatelessWidget {
  const KanbanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'KPI Drive Kanban',
      theme: buildAppTheme(),
      home: const KanbanBoardPage(),
    );
  }
}
