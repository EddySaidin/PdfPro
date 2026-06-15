import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/services/compression_service.dart';

class CompressDialog extends ConsumerStatefulWidget {
  const CompressDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<CompressDialog> createState() => _CompressDialogState();
}

class _CompressDialogState extends ConsumerState<CompressDialog> {
  CompressionQuality _quality = CompressionQuality.medium;
  bool _compressing = false;
  int? _originalSize;
  int? _compressedSize;

  @override
  Widget build(BuildContext context) {
    final doc = widget.ref.read(currentDocumentProvider);

    return AlertDialog(
      title: const Text('Compress PDF'),
      content: SizedBox(
        width: 350,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Reduce file size by re-encoding page images.'),
            const SizedBox(height: 16),
            ...CompressionQuality.values.map((q) {
              final label = switch (q) {
                CompressionQuality.low => 'Low (smallest file)',
                CompressionQuality.medium => 'Medium (balanced)',
                CompressionQuality.high => 'High (best quality)',
              };
              return RadioListTile<CompressionQuality>(
                title: Text(label),
                value: q,
                groupValue: _quality,
                onChanged: _compressing
                    ? null
                    : (v) => setState(() => _quality = v!),
              );
            }),
            if (_originalSize != null && _compressedSize != null) ...[
              const Divider(),
              Text('Before: ${(_originalSize! / 1024).toStringAsFixed(1)} KB'),
              Text('After: ${(_compressedSize! / 1024).toStringAsFixed(1)} KB'),
              Text(
                'Saved: ${((1 - _compressedSize! / _originalSize!) * 100).toStringAsFixed(0)}%',
                style: const TextStyle(color: Colors.green),
              ),
            ],
            if (_compressing)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _compressing || doc == null ? null : _compress,
          child: const Text('Compress'),
        ),
      ],
    );
  }

  Future<void> _compress() async {
    final doc = widget.ref.read(currentDocumentProvider);
    if (doc == null) return;

    setState(() => _compressing = true);
    try {
      final service = CompressionService();
      _originalSize = doc.pdfBytes.length;
      final compressed = await service.compress(doc.pdfBytes, _quality);
      _compressedSize = compressed.length;
      doc.pdfBytes = compressed;
      doc.isDirty = true;
      widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
    } finally {
      setState(() => _compressing = false);
    }
  }
}
