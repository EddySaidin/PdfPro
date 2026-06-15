import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/services/overlay_service.dart';
import 'package:pdf_pro/services/page_service.dart';

class ThumbnailPanel extends ConsumerStatefulWidget {
  const ThumbnailPanel({super.key});

  @override
  ConsumerState<ThumbnailPanel> createState() => _ThumbnailPanelState();
}

class _ThumbnailPanelState extends ConsumerState<ThumbnailPanel> {
  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(currentDocumentProvider);
    if (doc == null) return const SizedBox.shrink();

    final currentPage = ref.watch(currentPageProvider);
    final documentRef = PdfDocumentRefData(
      doc.pdfBytes,
      sourceName: 'thumb:${doc.pdfBytes.hashCode}',
    );

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Text('Pages', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () =>
                    ref.read(leftSidebarVisibleProvider.notifier).state = false,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: PdfDocumentViewBuilder(
            documentRef: documentRef,
            builder: (context, document) {
              if (document == null) {
                return const Center(child: CircularProgressIndicator());
              }

              return ReorderableListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: document.pages.length,
                onReorder: (oldIndex, newIndex) async {
                  if (newIndex > oldIndex) newIndex--;
                  if (oldIndex == newIndex) return;

                  DebugLog.feature('Thumbnail', 'reorder', data: {
                    'from': oldIndex,
                    'to': newIndex,
                  });

                  final currentDoc = ref.read(currentDocumentProvider);
                  if (currentDoc == null) return;

                  final count = document.pages.length;
                  final order = List.generate(count, (i) => i);
                  final moved = order.removeAt(oldIndex);
                  order.insert(newIndex, moved);

                  currentDoc.pdfBytes =
                      await PageService().reorderPages(currentDoc.pdfBytes, order);
                  OverlayService().remapPagesAfterReorder(currentDoc, order);
                  currentDoc.isDirty = true;

                  ref.read(currentDocumentProvider.notifier).updateDocument(currentDoc);
                  ref.read(currentPageProvider.notifier).state = newIndex;
                },
                itemBuilder: (context, index) {
                  return _ThumbnailTile(
                    key: ValueKey(index),
                    pageNumber: index + 1,
                    isSelected: index == currentPage,
                    page: document.pages[index],
                    onTap: () {
                      DebugLog.feature('Thumbnail', 'page selected', data: {
                        'index': index,
                      });
                      ref.read(currentPageProvider.notifier).state = index;
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ThumbnailTile extends StatefulWidget {
  const _ThumbnailTile({
    super.key,
    required this.pageNumber,
    required this.isSelected,
    required this.page,
    required this.onTap,
  });

  final int pageNumber;
  final bool isSelected;
  final PdfPage page;
  final VoidCallback onTap;

  @override
  State<_ThumbnailTile> createState() => _ThumbnailTileState();
}

class _ThumbnailTileState extends State<_ThumbnailTile> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _loadThumbnail() async {
    final scale = AppConstants.thumbnailWidth / widget.page.width;
    final rendered = await widget.page.render(
      fullWidth: widget.page.width * scale,
      fullHeight: widget.page.height * scale,
    );
    if (rendered == null || !mounted) return;
    try {
      final image = await rendered.createImage();
      rendered.dispose();
      if (mounted) setState(() => _image = image);
    } catch (_) {
      rendered.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final aspectRatio = widget.page.width / widget.page.height;

    return InkWell(
      onTap: widget.onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border.all(
            color: widget.isSelected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
            width: widget.isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: aspectRatio.clamp(0.4, 2.0),
              child: _image != null
                  ? RawImage(image: _image, fit: BoxFit.contain)
                  : const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '${widget.pageNumber}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
