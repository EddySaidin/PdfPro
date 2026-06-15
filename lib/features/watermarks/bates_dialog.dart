import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:uuid/uuid.dart';

class BatesDialog extends ConsumerStatefulWidget {
  const BatesDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<BatesDialog> createState() => _BatesDialogState();
}

class _BatesDialogState extends ConsumerState<BatesDialog> {
  final _prefixController = TextEditingController();
  final _suffixController = TextEditingController();
  int _startNumber = 1;
  int _digits = 6;
  BatesPosition _position = BatesPosition.bottomRight;
  double _fontSize = 10;

  @override
  void dispose() {
    _prefixController.dispose();
    _suffixController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Bates Numbering'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _prefixController,
              decoration: const InputDecoration(
                labelText: 'Prefix',
                border: OutlineInputBorder(),
              ),
            ),
            TextField(
              controller: _suffixController,
              decoration: const InputDecoration(
                labelText: 'Suffix',
                border: OutlineInputBorder(),
              ),
            ),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Starting Number',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              onChanged: (v) => _startNumber = int.tryParse(v) ?? 1,
            ),
            Text('Digits: $_digits'),
            Slider(
              value: _digits.toDouble(),
              min: 3,
              max: 10,
              divisions: 7,
              label: '$_digits',
              onChanged: (v) => setState(() => _digits = v.round()),
            ),
            DropdownButtonFormField<BatesPosition>(
              value: _position,
              decoration: const InputDecoration(labelText: 'Position'),
              items: BatesPosition.values
                  .map((p) => DropdownMenuItem(value: p, child: Text(p.name)))
                  .toList(),
              onChanged: (v) => setState(() => _position = v ?? _position),
            ),
            Text('Font Size: ${_fontSize.round()}'),
            Slider(
              value: _fontSize,
              min: 8,
              max: 24,
              onChanged: (v) => setState(() => _fontSize = v),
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
                  .removeWhere((i) => i.type == OverlayItemType.bates);
              widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
            }
            Navigator.pop(context);
          },
          child: const Text('Remove Bates'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _apply, child: const Text('Apply')),
      ],
    );
  }

  Future<void> _apply() async {
    final doc = widget.ref.read(currentDocumentProvider);
    if (doc == null) return;

    doc.overlay.items.removeWhere((i) => i.type == OverlayItemType.bates);

    final pdfDoc = await PdfDocument.openData(doc.pdfBytes);
    try {
      for (var i = 0; i < pdfDoc.pages.length; i++) {
        final item = OverlayItem(
          id: const Uuid().v4(),
          type: OverlayItemType.bates,
          pageIndex: i,
          bounds: Rect.zero,
          batesPrefix: _prefixController.text,
          batesSuffix: _suffixController.text,
          batesNumber: _startNumber + i,
          batesDigits: _digits,
          batesPosition: _position,
          fontSize: _fontSize,
        );
        doc.overlay.items.add(item);
      }
      doc.isDirty = true;
      widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
    } finally {
      await pdfDoc.dispose();
    }

    if (mounted) Navigator.pop(context);
  }
}
