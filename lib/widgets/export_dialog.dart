import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/features/editor/toolbar/editor_actions.dart';

class ExportDialog extends StatelessWidget {
  const ExportDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final actions = EditorActions(ref, context);

    return AlertDialog(
      title: const Text('Export'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.description),
            title: const Text('Word (.docx)'),
            subtitle: const Text('Layout may vary'),
            onTap: () {
              Navigator.pop(context);
              actions.exportDocx();
            },
          ),
          ListTile(
            leading: const Icon(Icons.text_snippet),
            title: const Text('Plain Text (.txt)'),
            onTap: () {
              Navigator.pop(context);
              actions.exportText();
            },
          ),
          ListTile(
            leading: const Icon(Icons.image),
            title: const Text('Images (PNG per page)'),
            onTap: () {
              Navigator.pop(context);
              actions.exportImages();
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
