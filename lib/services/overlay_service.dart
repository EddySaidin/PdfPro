import 'dart:ui';

import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';

class OverlayService {
  static const _tag = 'Overlay';

  bool appliesToPage(OverlayItem item, int pageIndex) {
    if (item.type == OverlayItemType.watermark) {
      switch (item.watermarkScope) {
        case WatermarkScope.all:
          return true;
        case WatermarkScope.odd:
          return pageIndex.isOdd;
        case WatermarkScope.even:
          return pageIndex.isEven;
        case WatermarkScope.range:
          final start = item.pageRangeStart ?? 0;
          final end = item.pageRangeEnd ?? 999999;
          return pageIndex >= start && pageIndex <= end;
      }
    }
    if (item.type == OverlayItemType.headerFooter ||
        item.type == OverlayItemType.bates) {
      return true;
    }
    return item.pageIndex == pageIndex;
  }

  List<OverlayItem> itemsVisibleOnPage(PdfProDocument doc, int pageIndex) =>
      doc.overlay.items
          .where((i) => appliesToPage(i, pageIndex))
          .toList()
        ..sort((a, b) => a.zIndex.compareTo(b.zIndex));

  bool _isDocumentWide(OverlayItem item) =>
      item.type == OverlayItemType.watermark ||
      item.type == OverlayItemType.headerFooter ||
      item.type == OverlayItemType.bates;

  void remapPagesAfterInsert(PdfProDocument doc, int insertAt) {
    DebugLog.feature(_tag, 'remapPagesAfterInsert', data: {'insertAt': insertAt});
    for (var i = 0; i < doc.overlay.items.length; i++) {
      final item = doc.overlay.items[i];
      if (!_isDocumentWide(item) && item.pageIndex >= insertAt) {
        doc.overlay.items[i] =
            item.copyWith(pageIndex: item.pageIndex + 1);
      }
    }
    doc.isDirty = true;
  }

  void remapPagesAfterDelete(PdfProDocument doc, int deletedIndex) {
    DebugLog.feature(_tag, 'remapPagesAfterDelete', data: {
      'deletedIndex': deletedIndex,
    });
    doc.overlay.items.removeWhere(
      (item) => !_isDocumentWide(item) && item.pageIndex == deletedIndex,
    );
    for (var i = 0; i < doc.overlay.items.length; i++) {
      final item = doc.overlay.items[i];
      if (!_isDocumentWide(item) && item.pageIndex > deletedIndex) {
        doc.overlay.items[i] =
            item.copyWith(pageIndex: item.pageIndex - 1);
      }
    }
    doc.isDirty = true;
  }

  void remapPagesAfterReorder(PdfProDocument doc, List<int> pageOrder) {
    DebugLog.feature(_tag, 'remapPagesAfterReorder', data: {
      'order': pageOrder,
    });
    for (var i = 0; i < doc.overlay.items.length; i++) {
      final item = doc.overlay.items[i];
      if (_isDocumentWide(item)) continue;
      final newIndex = pageOrder.indexOf(item.pageIndex);
      if (newIndex >= 0 && newIndex != item.pageIndex) {
        doc.overlay.items[i] = item.copyWith(pageIndex: newIndex);
      }
    }
    doc.isDirty = true;
  }

  OverlayItem? hitTest(PdfProDocument doc, int pageIndex, Offset point) {
    const pad = 6.0;
    final items = itemsVisibleOnPage(doc, pageIndex).reversed;
    for (final item in items) {
      if (item.bounds.inflate(pad).contains(point)) {
        DebugLog.feature(_tag, 'hitTest hit', data: {
          'page': pageIndex,
          'type': item.type.name,
          'id': item.id,
        });
        return item;
      }
    }
    return null;
  }

  void addItem(PdfProDocument doc, OverlayItem item) {
    DebugLog.feature(_tag, 'addItem', data: {
      'type': item.type.name,
      'page': item.pageIndex,
    });
    item.zIndex = doc.overlay.items.length;
    doc.overlay.items.add(item);
    doc.isDirty = true;
  }

  void removeItem(PdfProDocument doc, String id) {
    DebugLog.feature(_tag, 'removeItem', data: {'id': id});
    doc.overlay.items.removeWhere((i) => i.id == id);
    doc.isDirty = true;
  }

  void updateItem(PdfProDocument doc, OverlayItem item) {
    DebugLog.feature(_tag, 'updateItem', data: {
      'id': item.id,
      'type': item.type.name,
    });
    final index = doc.overlay.items.indexWhere((i) => i.id == item.id);
    if (index >= 0) {
      doc.overlay.items[index] = item;
      doc.isDirty = true;
    }
  }

  OverlayItem? getById(PdfProDocument doc, String id) {
    try {
      return doc.overlay.items.firstWhere((i) => i.id == id);
    } catch (_) {
      return null;
    }
  }

  void addReply(PdfProDocument doc, String itemId, CommentReply reply) {
    final item = getById(doc, itemId);
    if (item == null) return;
    item.replies.add(reply);
    doc.isDirty = true;
  }

  void resolveComment(PdfProDocument doc, String itemId, bool resolved) {
    final item = getById(doc, itemId);
    if (item == null) return;
    item.resolved = resolved;
    doc.isDirty = true;
  }

  List<OverlayItem> allComments(PdfProDocument doc) {
    return doc.overlay.items
        .where((i) =>
            i.isComment ||
            i.type == OverlayItemType.note ||
            i.type == OverlayItemType.callout)
        .toList();
  }

  void removeBatesNumbering(PdfProDocument doc) {
    doc.overlay.items
        .removeWhere((i) => i.type == OverlayItemType.bates);
    doc.isDirty = true;
  }

  void removeWatermarks(PdfProDocument doc) {
    doc.overlay.items
        .removeWhere((i) => i.type == OverlayItemType.watermark);
    doc.isDirty = true;
  }
}
