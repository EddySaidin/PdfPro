import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/pdf_viewer_controller_provider.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/features/editor/inline_text_edit_coords.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/services/pdf_text_detection_service.dart';
import 'package:pdf_pro/widgets/text_replace_dialog.dart';
import 'package:uuid/uuid.dart';

/// Applies text-replacement overlays from the replace dialog result.
class TextReplaceHelper {
  static const _tag = 'TextReplace';
  static const _uuid = Uuid();

  static Future<int> apply({
    required WidgetRef ref,
    required BuildContext context,
    required String author,
    required int pageIndex,
    required TextReplaceResult result,
    required DetectedPdfText? primaryHit,
    required Rect fallbackBounds,
    required double fontSize,
    required int color,
  }) async {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return 0;

    final original = result.originalText.trim();
    final replacement = result.replacementText;

    final hits = await _resolveHits(
      ref: ref,
      pageIndex: pageIndex,
      scope: result.scope,
      searchText: original,
      primaryHit: primaryHit,
      fallbackBounds: fallbackBounds,
      fontSize: fontSize,
    );

    if (hits.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No text occurrences found to replace.')),
        );
      }
      return 0;
    }

    final overlayItems = hits
        .map(
          (hit) => OverlayItem(
            id: _uuid.v4(),
            type: OverlayItemType.textEdit,
            pageIndex: hit.pageIndex,
            bounds: hit.bounds,
            author: author,
            color: color,
            whiteOut: true,
            originalText: original.isEmpty ? null : original,
            text: replacement,
            fontSize: hit.fontSize,
          ),
        )
        .toList();

    final commands = overlayItems
        .map((item) => AddOverlayCommand(doc, item))
        .toList();

    if (commands.length == 1) {
      ref.read(undoStackProvider.notifier).execute(commands.first);
      ref.read(selectedOverlayIdProvider.notifier).state =
          overlayItems.first.id;
    } else {
      ref.read(undoStackProvider.notifier).execute(
            CompoundCommand(
              commands,
              description: 'Replace text (${commands.length})',
            ),
          );
      ref.read(selectedOverlayIdProvider.notifier).state =
          overlayItems.last.id;
    }

    DebugLog.feature(_tag, 'applied', data: {'count': commands.length});

    if (context.mounted && commands.length > 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Replaced ${commands.length} occurrences.'),
        ),
      );
    }

    return commands.length;
  }

  static Future<void> updateExisting({
    required WidgetRef ref,
    required String overlayId,
    required String replacementText,
  }) async {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;

    final current = doc.overlay.items.where((i) => i.id == overlayId).firstOrNull;
    if (current == null) return;

    ref.read(undoStackProvider.notifier).execute(
          UpdateOverlayCommand(
            doc,
            overlayId,
            current.copyWith(text: replacementText),
            current,
          ),
        );
  }

  static void startInlineEdit({
    required WidgetRef ref,
    required InlineTextEditSession session,
  }) {
    ref.read(inlineTextEditProvider.notifier).state = session;
  }

  static void startInlineEditForOverlay({
    required WidgetRef ref,
    required OverlayItem item,
  }) {
    startInlineEdit(
      ref: ref,
      session: InlineTextEditSession(
        pageIndex: item.pageIndex,
        pageBounds: item.bounds,
        originalText: item.originalText ?? '',
        initialText: item.text ?? '',
        fontSize: item.fontSize,
        overlayItemId: item.id,
      ),
    );
  }

  static Future<List<({int pageIndex, Rect bounds, double fontSize})>> _resolveHits({
    required WidgetRef ref,
    required int pageIndex,
    required TextReplaceScope scope,
    required String searchText,
    required DetectedPdfText? primaryHit,
    required Rect fallbackBounds,
    required double fontSize,
  }) async {
    if (scope == TextReplaceScope.single || searchText.isEmpty) {
      final hit = primaryHit;
      if (hit != null) {
        return [
          (
            pageIndex: pageIndex,
            bounds: hit.bounds,
            fontSize: hit.fontSize,
          ),
        ];
      }
      return [
        (
          pageIndex: pageIndex,
          bounds: fallbackBounds,
          fontSize: fontSize,
        ),
      ];
    }

    final controller = ref.read(pdfViewerControllerProvider);
    final doc = ref.read(currentDocumentProvider);
    final service = ref.read(pdfTextDetectionServiceProvider);
    if (controller == null || !controller.isReady || doc == null) {
      return const [];
    }

    final pageSizes = controller.layout.pageLayouts.map((r) => r.size).toList();
    final pageIndices = switch (scope) {
      TextReplaceScope.currentPage => [pageIndex],
      TextReplaceScope.entireDocument =>
        List.generate(pageSizes.length, (i) => i),
      TextReplaceScope.single => [pageIndex],
    };

    final found = await controller.useDocument<List<({int pageIndex, Rect bounds, double fontSize})>>(
      (document) async {
        final occurrences = await service.findOccurrences(
          document: document,
          searchText: searchText,
          pageSizes: pageSizes,
          pdfBytes: doc.pdfBytes,
          pageIndices: pageIndices,
        );
        return occurrences
            .map(
              (o) => (
                pageIndex: o.pageIndex,
                bounds: o.hit.bounds,
                fontSize: o.hit.fontSize,
              ),
            )
            .toList();
      },
    );

    return found ?? const [];
  }
}
