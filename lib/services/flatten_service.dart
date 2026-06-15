import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/services/overlay_service.dart';
import 'package:pdf_pro/services/pdf_builder_service.dart';
import 'package:pdfrx/pdfrx.dart';

class FlattenService {
  static const _tag = 'Flatten';

  final _builder = PdfBuilderService();
  final _overlayService = OverlayService();

  Future<Uint8List> flatten(PdfProDocument doc) =>
      DebugLog.trace(_tag, 'flatten', () async {
    final pdfDoc = await PdfDocument.openData(doc.pdfBytes);
    try {
      final pageImages = <({Uint8List jpegBytes, double width, double height})>[];

      for (var pageIndex = 0; pageIndex < pdfDoc.pages.length; pageIndex++) {
        final page = pdfDoc.pages[pageIndex];
        const scale = 2.0;
        final rendered = await page.render(
          fullWidth: page.width * scale,
          fullHeight: page.height * scale,
        );

        img.Image composite;
        if (rendered != null) {
          composite = img.Image.fromBytes(
            width: rendered.width,
            height: rendered.height,
            bytes: rendered.pixels.buffer,
            numChannels: 4,
            order: img.ChannelOrder.rgba,
          );
        } else {
          composite = img.Image(
            width: (page.width * scale).round(),
            height: (page.height * scale).round(),
          );
          img.fill(composite, color: img.ColorRgba8(255, 255, 255, 255));
        }

        _drawOverlays(
          composite,
          doc.overlay.itemsForPage(pageIndex),
          page.width,
          page.height,
          scale,
          pageIndex,
          pdfDoc.pages.length,
          doc.overlay.documentTitle,
        );

        pageImages.add((
          jpegBytes: Uint8List.fromList(img.encodeJpg(composite, quality: 92)),
          width: page.width,
          height: page.height,
        ));
      }

      return _builder.buildFromPageImages(pageImages);
    } finally {
      await pdfDoc.dispose();
    }
      }, args: {
        'overlays': doc.overlay.items.length,
        'bytes': doc.pdfBytes.length,
      });

  void _drawOverlays(
    img.Image image,
    List<OverlayItem> items,
    double pageWidth,
    double pageHeight,
    double scale,
    int pageIndex,
    int totalPages,
    String title,
  ) {
    for (final item in items) {
      if (!_overlayService.appliesToPage(item, pageIndex)) continue;

      final color = Color(item.color);
      final a = (item.opacity * 255).round().clamp(0, 255);

      switch (item.type) {
        case OverlayItemType.highlight:
          _fillRect(image, item.bounds, scale, color, (a * 0.4).round());
        case OverlayItemType.underline:
        case OverlayItemType.line:
          _drawLine(image, item.bounds, scale, color, a, item.strokeWidth);
        case OverlayItemType.strikethrough:
          _drawStrike(image, item.bounds, scale, color, a);
        case OverlayItemType.rectangle:
          _strokeRect(image, item.bounds, scale, color, a);
        case OverlayItemType.ellipse:
          _fillRect(image, item.bounds, scale, color, (a * 0.3).round());
        case OverlayItemType.textBox:
        case OverlayItemType.textEdit:
        case OverlayItemType.note:
        case OverlayItemType.callout:
        case OverlayItemType.stamp:
          if (item.whiteOut) {
            _fillRect(image, item.bounds, scale, Colors.white, 255);
          }
          if (item.text != null && item.text!.isNotEmpty) {
            _fillRect(image, item.bounds, scale, color, (a * 0.15).round());
          }
        case OverlayItemType.freehand:
          _drawFreehand(image, item.points, scale, color, a, item.strokeWidth);
        case OverlayItemType.watermark:
          _fillRect(
            image,
            Rect.fromLTWH(pageWidth * 0.2, pageHeight * 0.45, pageWidth * 0.6, 40),
            scale,
            color,
            (a * 0.2).round(),
          );
        case OverlayItemType.bates:
          final batesBounds = _batesBounds(
            item.batesPosition,
            pageWidth,
            pageHeight,
          );
          _fillRect(image, batesBounds, scale, color, a);
        case OverlayItemType.headerFooter:
          if (item.headerText != null) {
            _fillRect(
              image,
              Rect.fromLTWH(36, 12, pageWidth - 72, 24),
              scale,
              Colors.black87,
              200,
            );
          }
          if (item.footerText != null) {
            _fillRect(
              image,
              Rect.fromLTWH(36, pageHeight - 36, pageWidth - 72, 24),
              scale,
              Colors.black87,
              200,
            );
          }
        default:
          _fillRect(image, item.bounds, scale, color, (a * 0.2).round());
      }
    }
  }

  Rect _batesBounds(BatesPosition pos, double w, double h) {
    const bw = 120.0;
    const bh = 20.0;
    return switch (pos) {
      BatesPosition.topLeft => const Rect.fromLTWH(12, 12, bw, bh),
      BatesPosition.topCenter => Rect.fromLTWH((w - bw) / 2, 12, bw, bh),
      BatesPosition.topRight => Rect.fromLTWH(w - bw - 12, 12, bw, bh),
      BatesPosition.middleLeft => Rect.fromLTWH(12, (h - bh) / 2, bw, bh),
      BatesPosition.middleCenter =>
        Rect.fromLTWH((w - bw) / 2, (h - bh) / 2, bw, bh),
      BatesPosition.middleRight =>
        Rect.fromLTWH(w - bw - 12, (h - bh) / 2, bw, bh),
      BatesPosition.bottomLeft => Rect.fromLTWH(12, h - bh - 12, bw, bh),
      BatesPosition.bottomCenter =>
        Rect.fromLTWH((w - bw) / 2, h - bh - 12, bw, bh),
      BatesPosition.bottomRight =>
        Rect.fromLTWH(w - bw - 12, h - bh - 12, bw, bh),
    };
  }

  void _fillRect(
    img.Image image,
    Rect bounds,
    double scale,
    Color color,
    int alpha,
  ) {
    final x = (bounds.left * scale).round();
    final y = (bounds.top * scale).round();
    final w = (bounds.width * scale).round();
    final h = (bounds.height * scale).round();
    img.fillRect(
      image,
      x1: x,
      y1: y,
      x2: x + w,
      y2: y + h,
      color: img.ColorRgba8(
        (color.r * 255).round(),
        (color.g * 255).round(),
        (color.b * 255).round(),
        alpha,
      ),
    );
  }

  void _strokeRect(
    img.Image image,
    Rect bounds,
    double scale,
    Color color,
    int alpha,
  ) {
    _fillRect(image, bounds, scale, color, alpha);
  }

  void _drawLine(
    img.Image image,
    Rect bounds,
    double scale,
    Color color,
    int alpha,
    double strokeWidth,
  ) {
    img.drawLine(
      image,
      x1: (bounds.left * scale).round(),
      y1: (bounds.bottom * scale).round(),
      x2: (bounds.right * scale).round(),
      y2: (bounds.top * scale).round(),
      color: img.ColorRgba8(
        (color.r * 255).round(),
        (color.g * 255).round(),
        (color.b * 255).round(),
        alpha,
      ),
      thickness: (strokeWidth * scale).round().clamp(1, 20),
    );
  }

  void _drawStrike(
    img.Image image,
    Rect bounds,
    double scale,
    Color color,
    int alpha,
  ) {
    final midY = (bounds.top + bounds.bottom) / 2;
    img.drawLine(
      image,
      x1: (bounds.left * scale).round(),
      y1: (midY * scale).round(),
      x2: (bounds.right * scale).round(),
      y2: (midY * scale).round(),
      color: img.ColorRgba8(
        (color.r * 255).round(),
        (color.g * 255).round(),
        (color.b * 255).round(),
        alpha,
      ),
    );
  }

  void _drawFreehand(
    img.Image image,
    List<Offset> points,
    double scale,
    Color color,
    int alpha,
    double strokeWidth,
  ) {
    if (points.length < 2) return;
    for (var i = 0; i < points.length - 1; i++) {
      img.drawLine(
        image,
        x1: (points[i].dx * scale).round(),
        y1: (points[i].dy * scale).round(),
        x2: (points[i + 1].dx * scale).round(),
        y2: (points[i + 1].dy * scale).round(),
        color: img.ColorRgba8(
          (color.r * 255).round(),
          (color.g * 255).round(),
          (color.b * 255).round(),
          alpha,
        ),
        thickness: (strokeWidth * scale).round().clamp(1, 20),
      );
    }
  }
}
