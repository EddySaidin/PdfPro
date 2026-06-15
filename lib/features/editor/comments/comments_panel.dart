import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/services/conversion_service.dart';
import 'package:pdf_pro/services/overlay_service.dart';

class CommentsPanel extends ConsumerWidget {
  const CommentsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(currentDocumentProvider);
    if (doc == null) return const SizedBox.shrink();

    final overlayService = OverlayService();
    final comments = overlayService.allComments(doc);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Text('Comments (${comments.length})',
                  style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _exportComments(context, ref, comments),
                icon: const Icon(Icons.file_download, size: 18),
                label: const Text('Export Summary'),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () =>
                    ref.read(commentsPanelVisibleProvider.notifier).state = false,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: comments.isEmpty
              ? const Center(child: Text('No comments yet'))
              : ListView.builder(
                  itemCount: comments.length,
                  itemBuilder: (context, index) {
                    final c = comments[index];
                    return _CommentTile(
                      item: c,
                      onReply: (text) => _reply(ref, c.id, text),
                      onResolve: () => _resolve(ref, c.id, !c.resolved),
                      onDelete: () => _delete(ref, c.id),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _reply(WidgetRef ref, String id, String text) async {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;
    final settings = ref.read(settingsServiceProvider);
    final author = await settings.userName;
    OverlayService().addReply(
      doc,
      id,
      CommentReply(author: author, text: text),
    );
    ref.read(currentDocumentProvider.notifier).updateDocument(doc);
  }

  void _resolve(WidgetRef ref, String id, bool resolved) {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;
    OverlayService().resolveComment(doc, id, resolved);
    ref.read(currentDocumentProvider.notifier).updateDocument(doc);
  }

  void _delete(WidgetRef ref, String id) {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;
    OverlayService().removeItem(doc, id);
    ref.read(currentDocumentProvider.notifier).updateDocument(doc);
  }

  Future<void> _exportComments(
    BuildContext context,
    WidgetRef ref,
    List<OverlayItem> comments,
  ) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Export Comments Summary',
      fileName: 'comments_summary.pdf',
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (path == null) return;

    final data = comments
        .map((c) => (
              author: c.author,
              type: c.type.name,
              text: c.text ?? '',
              page: c.pageIndex + 1,
              date: c.createdAt,
            ))
        .toList();

    await ConversionService().exportCommentsSummary(data, path);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comments summary exported')),
      );
    }
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.item,
    required this.onReply,
    required this.onResolve,
    required this.onDelete,
  });

  final OverlayItem item;
  final void Function(String text) onReply;
  final VoidCallback onResolve;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final replyController = TextEditingController();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(
                  label: Text('Page ${item.pageIndex + 1}'),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
                Text(item.type.name,
                    style: Theme.of(context).textTheme.labelSmall),
                if (item.resolved)
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Icon(Icons.check_circle, color: Colors.green, size: 16),
                  ),
                const Spacer(),
                Text(
                  DateFormat.yMMMd().add_jm().format(item.createdAt),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            Text('${item.author}: ${item.text ?? ''}'),
            if (item.replies.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final r in item.replies)
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 4),
                  child: Text('↳ ${r.author}: ${r.text}',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: replyController,
                    decoration: const InputDecoration(
                      hintText: 'Reply...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, size: 18),
                  onPressed: () {
                    if (replyController.text.isNotEmpty) {
                      onReply(replyController.text);
                      replyController.clear();
                    }
                  },
                ),
                IconButton(
                  icon: Icon(
                    item.resolved ? Icons.undo : Icons.check,
                    size: 18,
                  ),
                  tooltip: item.resolved ? 'Unresolve' : 'Resolve',
                  onPressed: onResolve,
                ),
                IconButton(
                  icon: const Icon(Icons.delete, size: 18),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
