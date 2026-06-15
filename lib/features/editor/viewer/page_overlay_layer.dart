import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/services/overlay_service.dart';

/// Paints overlay annotations for a single PDF page (no pointer handling).
class PageOverlayPaint extends ConsumerWidget {
  const PageOverlayPaint({super.key, required this.pageIndex});

  final int pageIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(currentDocumentProvider);
    if (doc == null) return const SizedBox.shrink();

    ref.watch(currentDocumentProvider.select((d) => d?.overlay.items.length));

    final selectedId = ref.watch(selectedOverlayIdProvider);
    final drag = ref.watch(editDragStateProvider);
    final movePreview = ref.watch(overlayMovePreviewProvider);
    final items = OverlayService().itemsVisibleOnPage(doc, pageIndex);

    Rect? dragRect;
    List<Offset> currentStroke = const [];
    if (drag != null && drag.pageIndex == pageIndex) {
      dragRect = Rect.fromPoints(drag.dragStart, drag.dragCurrent);
      currentStroke = drag.stroke;
    }

    final displayItems = items.map((item) {
      if (movePreview != null &&
          movePreview.itemId == item.id &&
          item.pageIndex == pageIndex) {
        return item.copyWith(bounds: movePreview.bounds);
      }
      return item;
    }).toList();

    return CustomPaint(
      painter: _OverlayPainter(
        items: displayItems,
        selectedId: selectedId,
        dragRect: dragRect,
        currentStroke: currentStroke,
        activeColor: ref.watch(activeColorProvider),
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _OverlayPainter extends CustomPainter {
  _OverlayPainter({
    required this.items,
    required this.selectedId,
    required this.activeColor,
    this.dragRect,
    this.currentStroke = const [],
  });

  final List<OverlayItem> items;
  final String? selectedId;
  final Rect? dragRect;
  final List<Offset> currentStroke;
  final int activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    for (final item in items) {
      final paint = Paint()
        ..color = Color(item.color).withValues(alpha: item.opacity)
        ..strokeWidth = item.strokeWidth;

      switch (item.type) {
        case OverlayItemType.highlight:
          canvas.drawRect(
            item.bounds,
            paint..color = Color(item.color).withValues(alpha: 0.35),
          );
        case OverlayItemType.underline:
          canvas.drawLine(
            Offset(item.bounds.left, item.bounds.bottom),
            Offset(item.bounds.right, item.bounds.bottom),
            paint
              ..style = PaintingStyle.stroke
              ..color = Color(item.color),
          );
        case OverlayItemType.strikethrough:
          final mid = (item.bounds.top + item.bounds.bottom) / 2;
          canvas.drawLine(
            Offset(item.bounds.left, mid),
            Offset(item.bounds.right, mid),
            paint
              ..style = PaintingStyle.stroke
              ..color = Color(item.color),
          );
        case OverlayItemType.rectangle:
          canvas.drawRect(
            item.bounds,
            paint
              ..style = PaintingStyle.stroke
              ..color = Color(item.color),
          );
        case OverlayItemType.ellipse:
          canvas.drawOval(item.bounds, paint..style = PaintingStyle.stroke);
        case OverlayItemType.line:
        case OverlayItemType.arrow:
          canvas.drawLine(
            Offset(item.bounds.left, item.bounds.bottom),
            Offset(item.bounds.right, item.bounds.top),
            paint..style = PaintingStyle.stroke,
          );
        case OverlayItemType.freehand:
          if (item.points.length >= 2) {
            final path = Path()
              ..moveTo(item.points.first.dx, item.points.first.dy);
            for (final p in item.points.skip(1)) {
              path.lineTo(p.dx, p.dy);
            }
            canvas.drawPath(
              path,
              paint
                ..style = PaintingStyle.stroke
                ..color = Color(item.color),
            );
          }
        case OverlayItemType.textEdit:
          if (item.whiteOut) {
            canvas.drawRect(item.bounds, Paint()..color = Colors.white);
          }
          _drawText(canvas, item);
        case OverlayItemType.textBox:
        case OverlayItemType.note:
        case OverlayItemType.callout:
          canvas.drawRect(
            item.bounds,
            Paint()
              ..color = Color(item.color).withValues(alpha: 0.08)
              ..style = PaintingStyle.fill,
          );
          canvas.drawRect(
            item.bounds,
            Paint()
              ..color = Color(item.color)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
          _drawText(canvas, item);
        case OverlayItemType.stamp:
          canvas.drawRect(
            item.bounds,
            Paint()
              ..color = Color(item.color)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          _drawText(canvas, item);
        case OverlayItemType.watermark:
          _drawWatermark(canvas, item, size);
        case OverlayItemType.image:
          canvas.drawRect(
            item.bounds,
            Paint()
              ..color = Colors.grey.withValues(alpha: 0.3)
              ..style = PaintingStyle.fill,
          );
          canvas.drawRect(
            item.bounds,
            Paint()
              ..color = Colors.blue
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        case OverlayItemType.signature:
          canvas.drawRect(
            item.bounds,
            Paint()
              ..color = Colors.blue.withValues(alpha: 0.2)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        default:
          canvas.drawRect(
            item.bounds,
            paint..color = Color(item.color).withValues(alpha: 0.2),
          );
      }

      if (item.id == selectedId) {
        canvas.drawRect(
          item.bounds,
          Paint()
            ..color = Colors.blue
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    if (dragRect != null) {
      canvas.drawRect(
        dragRect!,
        Paint()
          ..color = Color(activeColor).withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    if (currentStroke.length >= 2) {
      final path = Path()
        ..moveTo(currentStroke.first.dx, currentStroke.first.dy);
      for (final p in currentStroke.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = Color(activeColor)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _drawText(Canvas canvas, OverlayItem item) {
    if (item.text == null || item.text!.isEmpty) return;
    final textPainter = TextPainter(
      text: TextSpan(
        text: item.text,
        style: TextStyle(
          color: Color(item.color),
          fontSize: item.fontSize,
          fontWeight: item.bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: item.italic ? FontStyle.italic : FontStyle.normal,
          fontFamily: item.fontFamily,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: item.bounds.width.clamp(20, 1000));
    textPainter.paint(canvas, item.bounds.topLeft);
  }

  void _drawWatermark(Canvas canvas, OverlayItem item, Size size) {
    if (item.text == null || item.text!.isEmpty) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(item.rotation * math.pi / 180);
    final textPainter = TextPainter(
      text: TextSpan(
        text: item.text,
        style: TextStyle(
          color: Color(item.color).withValues(alpha: item.opacity),
          fontSize: 48,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width * 0.8);
    textPainter.paint(
      canvas,
      Offset(-textPainter.width / 2, -textPainter.height / 2),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter oldDelegate) => true;
}
