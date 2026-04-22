import 'package:flutter/services.dart';

Future<void> disableBrowserContextMenu() async {
  await BrowserContextMenu.disableContextMenu();
}
