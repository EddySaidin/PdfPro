import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:uuid/uuid.dart';

class HeaderFooterDialog extends ConsumerStatefulWidget {
  const HeaderFooterDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<HeaderFooterDialog> createState() =>
      _HeaderFooterDialogState();
}

class _HeaderFooterDialogState extends ConsumerState<HeaderFooterDialog> {
  final _headerLeft = TextEditingController();
  final _headerCenter = TextEditingController(text: '{title}');
  final _headerRight = TextEditingController(text: '{date}');
  final _footerLeft = TextEditingController();
  final _footerCenter = TextEditingController(text: 'Page {page} of {pages}');
  final _footerRight = TextEditingController();

  @override
  void dispose() {
    _headerLeft.dispose();
    _headerCenter.dispose();
    _headerRight.dispose();
    _footerLeft.dispose();
    _footerCenter.dispose();
    _footerRight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Headers & Footers'),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Dynamic fields: {page}, {pages}, {date}, {title}'),
              const SizedBox(height: 12),
              const Text('Header', style: TextStyle(fontWeight: FontWeight.bold)),
              _zoneField('Left', _headerLeft),
              _zoneField('Center', _headerCenter),
              _zoneField('Right', _headerRight),
              const SizedBox(height: 12),
              const Text('Footer', style: TextStyle(fontWeight: FontWeight.bold)),
              _zoneField('Left', _footerLeft),
              _zoneField('Center', _footerCenter),
              _zoneField('Right', _footerRight),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _apply, child: const Text('Apply')),
      ],
    );
  }

  Widget _zoneField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  void _apply() {
    final doc = widget.ref.read(currentDocumentProvider);
    if (doc == null) return;

    doc.overlay.items
        .removeWhere((i) => i.type == OverlayItemType.headerFooter);

    final headerParts = [
      _headerLeft.text,
      _headerCenter.text,
      _headerRight.text,
    ].where((s) => s.isNotEmpty).join(' | ');

    final footerParts = [
      _footerLeft.text,
      _footerCenter.text,
      _footerRight.text,
    ].where((s) => s.isNotEmpty).join(' | ');

    final item = OverlayItem(
      id: const Uuid().v4(),
      type: OverlayItemType.headerFooter,
      pageIndex: 0,
      bounds: Rect.zero,
      headerText: headerParts.isEmpty ? null : headerParts,
      footerText: footerParts.isEmpty ? null : footerParts,
    );

    widget.ref.read(undoStackProvider.notifier).execute(
          AddOverlayCommand(doc, item),
        );
    widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
    Navigator.pop(context);
  }
}
