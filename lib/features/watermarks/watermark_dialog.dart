import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:uuid/uuid.dart';

class WatermarkDialog extends ConsumerStatefulWidget {
  const WatermarkDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<WatermarkDialog> createState() => _WatermarkDialogState();
}

class _WatermarkDialogState extends ConsumerState<WatermarkDialog> {
  final _textController = TextEditingController(text: 'CONFIDENTIAL');
  WatermarkScope _scope = WatermarkScope.all;
  WatermarkVisibility _visibility = WatermarkVisibility.both;
  double _opacity = 0.3;
  double _rotation = -45;
  int _color = 0xFF888888;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Watermark'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _textController,
              decoration: const InputDecoration(
                labelText: 'Watermark Text',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<WatermarkScope>(
              value: _scope,
              decoration: const InputDecoration(labelText: 'Pages'),
              items: WatermarkScope.values
                  .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                  .toList(),
              onChanged: (v) => setState(() => _scope = v ?? _scope),
            ),
            DropdownButtonFormField<WatermarkVisibility>(
              value: _visibility,
              decoration: const InputDecoration(labelText: 'Visibility'),
              items: WatermarkVisibility.values
                  .map((v) => DropdownMenuItem(value: v, child: Text(v.name)))
                  .toList(),
              onChanged: (v) => setState(() => _visibility = v ?? _visibility),
            ),
            Text('Opacity: ${(_opacity * 100).round()}%'),
            Slider(
              value: _opacity,
              min: 0.05,
              max: 1,
              onChanged: (v) => setState(() => _opacity = v),
            ),
            Text('Rotation: ${_rotation.round()}°'),
            Slider(
              value: _rotation,
              min: -180,
              max: 180,
              onChanged: (v) => setState(() => _rotation = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            final doc = widget.ref.read(currentDocumentProvider);
            if (doc != null) {
              doc.overlay.items
                  .removeWhere((i) => i.type == OverlayItemType.watermark);
              widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
            }
            Navigator.pop(context);
          },
          child: const Text('Remove Watermarks'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _apply,
          child: const Text('Apply'),
        ),
      ],
    );
  }

  void _apply() {
    final doc = widget.ref.read(currentDocumentProvider);
    if (doc == null) return;

    final item = OverlayItem(
      id: const Uuid().v4(),
      type: OverlayItemType.watermark,
      pageIndex: 0,
      bounds: const Rect.fromLTWH(100, 400, 400, 60),
      text: _textController.text,
      color: _color,
      opacity: _opacity,
      rotation: _rotation,
      watermarkScope: _scope,
      watermarkVisibility: _visibility,
    );

    widget.ref.read(undoStackProvider.notifier).execute(
          AddOverlayCommand(doc, item),
        );
    widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
    Navigator.pop(context);
  }
}
