import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/features/editor/text_replace_helper.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/services/overlay_service.dart';

class PropertiesPanel extends ConsumerWidget {
  const PropertiesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(currentDocumentProvider);
    final selectedId = ref.watch(selectedOverlayIdProvider);
    final toolMode = ref.watch(toolModeProvider);

    if (doc == null) return const SizedBox.shrink();

    final overlayService = OverlayService();
    final item = selectedId != null
        ? overlayService.getById(doc, selectedId)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Text('Properties', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () =>
                    ref.read(rightSidebarVisibleProvider.notifier).state = false,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text('Tool: ${toolMode.name}',
                  style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 16),
              const Text('Annotation Color'),
              const SizedBox(height: 8),
              _ColorPresets(ref: ref),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => _pickColor(context, ref),
                child: const Text('Custom Color'),
              ),
              const SizedBox(height: 16),
              Text('Stroke Width: ${ref.watch(strokeWidthProvider).toStringAsFixed(0)}'),
              Slider(
                value: ref.watch(strokeWidthProvider),
                min: 1,
                max: 20,
                onChanged: (v) =>
                    ref.read(strokeWidthProvider.notifier).state = v,
              ),
              if (item != null) ...[
                const Divider(),
                Text('Selected: ${item.type.name}'),
                const SizedBox(height: 8),
                if (item.type == OverlayItemType.textEdit &&
                    item.originalText != null &&
                    item.originalText!.isNotEmpty)
                  Text(
                    'Was: ${item.originalText}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (item.text != null)
                  Text('Text: ${item.text}', maxLines: 3, overflow: TextOverflow.ellipsis),
                if (item.type == OverlayItemType.textBox ||
                    item.type == OverlayItemType.textEdit ||
                    item.type == OverlayItemType.callout ||
                    item.type == OverlayItemType.note)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      onPressed: () => _editItemText(context, ref, doc, item),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit Text'),
                    ),
                  ),
                Text('Opacity: ${(item.opacity * 100).round()}%'),
                Slider(
                  value: item.opacity,
                  min: 0,
                  max: 1,
                  onChanged: (v) {
                    final current =
                        overlayService.getById(doc, selectedId!) ?? item;
                    final updated = current.copyWith(opacity: v);
                    ref.read(undoStackProvider.notifier).execute(
                          UpdateOverlayCommand(
                            doc,
                            current.id,
                            updated,
                            current,
                          ),
                        );
                  },
                ),
                if (item.type == OverlayItemType.textBox ||
                    item.type == OverlayItemType.textEdit) ...[
                  Text('Font Size: ${item.fontSize.round()}'),
                  Slider(
                    value: item.fontSize,
                    min: 8,
                    max: 72,
                    onChanged: (v) {
                      final current =
                          overlayService.getById(doc, selectedId!) ?? item;
                      final updated = current.copyWith(fontSize: v);
                      ref.read(undoStackProvider.notifier).execute(
                            UpdateOverlayCommand(
                              doc,
                              current.id,
                              updated,
                              current,
                            ),
                          );
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('Bold'),
                    value: item.bold,
                    onChanged: (v) {
                      final current =
                          overlayService.getById(doc, selectedId!) ?? item;
                      final updated = current.copyWith(bold: v ?? false);
                      ref.read(undoStackProvider.notifier).execute(
                            UpdateOverlayCommand(
                              doc,
                              current.id,
                              updated,
                              current,
                            ),
                          );
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('Italic'),
                    value: item.italic,
                    onChanged: (v) {
                      final current =
                          overlayService.getById(doc, selectedId!) ?? item;
                      final updated = current.copyWith(italic: v ?? false);
                      ref.read(undoStackProvider.notifier).execute(
                            UpdateOverlayCommand(
                              doc,
                              current.id,
                              updated,
                              current,
                            ),
                          );
                    },
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    ref.read(undoStackProvider.notifier).execute(
                          RemoveOverlayCommand(doc, item),
                        );
                    ref.read(selectedOverlayIdProvider.notifier).state = null;
                  },
                  icon: const Icon(Icons.delete),
                  label: const Text('Delete'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _editItemText(
    BuildContext context,
    WidgetRef ref,
    PdfProDocument doc,
    OverlayItem item,
  ) async {
    if (item.type == OverlayItemType.textEdit) {
      TextReplaceHelper.startInlineEditForOverlay(ref: ref, item: item);
      return;
    }

    final controller = TextEditingController(text: item.text ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Text'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (text == null || text.isEmpty) return;

    final current = OverlayService().getById(doc, item.id);
    if (current == null) return;

    ref.read(undoStackProvider.notifier).execute(
          UpdateOverlayCommand(
            doc,
            item.id,
            current.copyWith(text: text),
            current,
          ),
        );
  }

  void _pickColor(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pick Color'),
        content: SingleChildScrollView(
          child: BlockPicker(
            pickerColor: Color(ref.read(activeColorProvider)),
            onColorChanged: (c) {
              ref.read(activeColorProvider.notifier).state = c.toARGB32();
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

class _ColorPresets extends ConsumerWidget {
  const _ColorPresets({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const colors = [
      Color(0xFFFFFF00),
      Color(0xFF90EE90),
      Color(0xFF87CEEB),
      Color(0xFFFFB6C1),
      Color(0xFFFF0000),
      Color(0xFF000000),
    ];

    return Wrap(
      spacing: 8,
      children: colors.map((c) {
        return GestureDetector(
          onTap: () =>
              ref.read(activeColorProvider.notifier).state = c.toARGB32(),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: c,
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }).toList(),
    );
  }
}
