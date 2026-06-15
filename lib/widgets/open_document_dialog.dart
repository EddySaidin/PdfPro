import 'package:flutter/material.dart';
import 'package:pdf_pro/models/open_pdf_option.dart';

/// Asks how to open a PDF: annotate or OCR-first (Acrobat-style).
Future<OpenPdfOption?> showOpenDocumentDialog(BuildContext context) {
  return showDialog<OpenPdfOption>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Open PDF'),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How would you like to work with this file?'),
          SizedBox(height: 16),
          _ModeTile(
            icon: Icons.picture_as_pdf,
            title: 'Open PDF',
            subtitle:
                'View, annotate, stamp, and edit text (OCR on demand via Python backend).',
          ),
          SizedBox(height: 12),
          _ModeTile(
            icon: Icons.document_scanner,
            title: 'Open with OCR',
            subtitle:
                'Recognize text on scanned pages first — searchable, editable PDF (like Acrobat Pro).',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, OpenPdfOption.annotate),
          child: const Text('Open PDF'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, OpenPdfOption.withOcr),
          child: const Text('Open with OCR'),
        ),
      ],
    ),
  );
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
