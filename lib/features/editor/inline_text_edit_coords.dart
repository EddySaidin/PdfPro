import 'package:flutter/material.dart';
import 'package:pdf_pro/services/pdf_text_detection_service.dart';
import 'package:pdfrx/pdfrx.dart';

/// Active in-place text edit over the PDF viewer.
class InlineTextEditSession {
  const InlineTextEditSession({
    required this.pageIndex,
    required this.pageBounds,
    required this.originalText,
    required this.initialText,
    required this.fontSize,
    this.overlayItemId,
    this.detectedHit,
    this.author,
  });

  final int pageIndex;
  final Rect pageBounds;
  final String originalText;
  final String initialText;
  final double fontSize;
  final String? overlayItemId;
  final DetectedPdfText? detectedHit;
  final String? author;
}

/// Converts page-local annotation bounds to viewer widget coordinates.
Rect pageBoundsToViewerRect({
  required Rect pageBounds,
  required int pageIndex,
  required PdfViewerController controller,
}) {
  if (!controller.isReady) return Rect.zero;
  if (pageIndex < 0 || pageIndex >= controller.layout.pageLayouts.length) {
    return Rect.zero;
  }

  final pageRect = controller.layout.pageLayouts[pageIndex];
  final docRect = Rect.fromLTWH(
    pageRect.left + pageBounds.left,
    pageRect.top + pageBounds.top,
    pageBounds.width,
    pageBounds.height,
  );
  return MatrixUtils.transformRect(controller.value, docRect);
}
