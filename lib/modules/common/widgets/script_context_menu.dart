import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:oasx/modules/home/config_actions.dart';
import 'package:oasx/modules/home/controllers/dashboard_controller.dart';
import 'package:oasx/modules/home/models/config_model.dart';
import 'package:oasx/translation/i18n_content.dart';

/// Shows the shared power/rename/export/delete context menu for a script.
Future<void> showScriptContextMenu({
  required BuildContext context,
  required HomeDashboardController controller,
  required ScriptModel script,
  required Offset globalPosition,
  required Future<void> Function(String scriptName) onRenameScript,
  required Future<void> Function(String scriptName) onDeleteScript,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  final isRunning = script.state.value == ScriptState.running;
  final selected = await showMenu<String>(
    context: context,
    position: RelativeRect.fromRect(
      globalPosition & const Size(1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      PopupMenuItem(
        value: 'power',
        child: Row(
          children: [
            Icon(
              isRunning ? Icons.stop_rounded : Icons.play_arrow_rounded,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(isRunning ? I18n.stop.tr : I18n.run.tr),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'rename',
        child: Row(
          children: [
            const Icon(Icons.edit_outlined, size: 18),
            const SizedBox(width: 8),
            Text(I18n.rename.tr),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'export',
        child: Row(
          children: [
            const Icon(Icons.file_upload_outlined, size: 18),
            const SizedBox(width: 8),
            Text(I18n.configExport.tr),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'delete',
        child: Row(
          children: [
            Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: 8),
            Text(
              I18n.delete.tr,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ),
      ),
    ],
  );
  switch (selected) {
    case 'power':
      await controller.applySelectionPowerToggle(
        sourceScript: script.name,
        enable: !isRunning,
      );
      break;
    case 'rename':
      await onRenameScript(script.name);
      break;
    case 'export':
      await ConfigActions.exportScript(name: script.name);
      break;
    case 'delete':
      await onDeleteScript(script.name);
      break;
  }
}
