import 'package:flutter/material.dart';

enum TextReplaceScope {
  single,
  currentPage,
  entireDocument,
}

class TextReplaceResult {
  const TextReplaceResult({
    required this.originalText,
    required this.replacementText,
    required this.scope,
  });

  final String originalText;
  final String replacementText;
  final TextReplaceScope scope;
}

/// Dialog for replacing PDF text: shows the original read-only and a field for
/// the new text, with optional replace-all scopes.
class TextReplaceDialog extends StatefulWidget {
  const TextReplaceDialog({
    super.key,
    required this.originalText,
    this.initialReplacement = '',
    this.showReplaceAllOptions = true,
  });

  final String originalText;
  final String initialReplacement;
  final bool showReplaceAllOptions;

  static Future<TextReplaceResult?> show(
    BuildContext context, {
    required String originalText,
    String initialReplacement = '',
    bool showReplaceAllOptions = true,
  }) {
    return showDialog<TextReplaceResult>(
      context: context,
      builder: (_) => TextReplaceDialog(
        originalText: originalText,
        initialReplacement: initialReplacement,
        showReplaceAllOptions: showReplaceAllOptions,
      ),
    );
  }

  @override
  State<TextReplaceDialog> createState() => _TextReplaceDialogState();
}

class _TextReplaceDialogState extends State<TextReplaceDialog> {
  late final TextEditingController _replacementController;
  TextReplaceScope _scope = TextReplaceScope.single;

  @override
  void initState() {
    super.initState();
    _replacementController =
        TextEditingController(text: widget.initialReplacement);
  }

  @override
  void dispose() {
    _replacementController.dispose();
    super.dispose();
  }

  bool get _hasOriginal => widget.originalText.trim().isNotEmpty;

  bool get _canSubmit {
    final replacement = _replacementController.text;
    if (replacement.trim().isEmpty) return false;
    if (_hasOriginal && replacement == widget.originalText) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(_hasOriginal ? 'Replace Text' : 'Edit Text'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_hasOriginal) ...[
              Text(
                'Original text',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: SelectableText(
                  widget.originalText,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              _hasOriginal ? 'Replacement text' : 'Text',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _replacementController,
              maxLines: 4,
              autofocus: true,
              decoration: InputDecoration(
                hintText: _hasOriginal
                    ? 'Type the new text...'
                    : 'Enter replacement text...',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_hasOriginal &&
                widget.showReplaceAllOptions &&
                widget.originalText.trim().length >= 2) ...[
              const SizedBox(height: 16),
              Text(
                'Apply to',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              RadioListTile<TextReplaceScope>(
                title: const Text('This occurrence only'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: TextReplaceScope.single,
                groupValue: _scope,
                onChanged: (v) => setState(() => _scope = v!),
              ),
              RadioListTile<TextReplaceScope>(
                title: const Text('All on this page'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: TextReplaceScope.currentPage,
                groupValue: _scope,
                onChanged: (v) => setState(() => _scope = v!),
              ),
              RadioListTile<TextReplaceScope>(
                title: const Text('All in document'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: TextReplaceScope.entireDocument,
                groupValue: _scope,
                onChanged: (v) => setState(() => _scope = v!),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _canSubmit
              ? () {
                  Navigator.pop(
                    context,
                    TextReplaceResult(
                      originalText: widget.originalText,
                      replacementText: _replacementController.text,
                      scope: _scope,
                    ),
                  );
                }
              : null,
          child: const Text('Replace'),
        ),
      ],
    );
  }
}
