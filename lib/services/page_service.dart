import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/services/pdf_builder_service.dart';

class PageService {
  PageService();

  static const _tag = 'PageService';

  final _builder = PdfBuilderService();

  Future<Uint8List> reorderPages(
    Uint8List pdfBytes,
    List<int> newOrder,
  ) =>
      DebugLog.trace(_tag, 'reorderPages', () async {
        final result = await _builder.rebuildPdf(pdfBytes, pageOrder: newOrder);
        DebugLog.feature(_tag, 'reordered', data: {'order': newOrder});
        return result;
      }, args: {'newOrder': newOrder});

  Future<Uint8List> deletePage(Uint8List pdfBytes, int pageIndex) =>
      DebugLog.trace(_tag, 'deletePage', () async {
        final count = await _builder.getPageCount(pdfBytes);
        if (count <= 1) {
          DebugLog.warn(_tag, 'deletePage: last page');
          return pdfBytes;
        }
        final order = List.generate(count, (i) => i)..removeAt(pageIndex);
        return _builder.rebuildPdf(pdfBytes, pageOrder: order);
      }, args: {'pageIndex': pageIndex});

  Future<Uint8List> rotatePage(
    Uint8List pdfBytes,
    int pageIndex,
    int degrees,
  ) =>
      DebugLog.trace(_tag, 'rotatePage', () async {
        final document = await pdfrx.PdfDocument.openData(pdfBytes);
        try {
          final count = document.pages.length;
          if (pageIndex < 0 || pageIndex >= count) {
            DebugLog.warn(_tag, 'rotatePage: invalid index');
            return pdfBytes;
          }

          final pages = await _builder.renderPdfPages(pdfBytes);
          final page = pages[pageIndex];
          final image = img.decodeJpg(page.jpegBytes);
          if (image == null) {
            DebugLog.warn(_tag, 'rotatePage: decode failed');
            return pdfBytes;
          }

          final rotated = img.copyRotate(image, angle: degrees.toDouble());
          final swap = degrees.abs() % 180 == 90;
          pages[pageIndex] = (
            jpegBytes: Uint8List.fromList(img.encodeJpg(rotated, quality: 92)),
            width: swap ? page.height : page.width,
            height: swap ? page.width : page.height,
          );
          return _builder.buildFromPageImages(pages);
        } finally {
          await document.dispose();
        }
      }, args: {'pageIndex': pageIndex, 'degrees': degrees});

  Future<Uint8List> insertBlankPage(
    Uint8List pdfBytes,
    int afterIndex,
  ) =>
      DebugLog.trace(_tag, 'insertBlankPage', () async {
        final document = await pdfrx.PdfDocument.openData(pdfBytes);
        try {
          final count = document.pages.length;
          final insertAt = (afterIndex + 1).clamp(0, count);

          var width = 595.0;
          var height = 842.0;
          if (count > 0) {
            final refPage = document.pages[afterIndex.clamp(0, count - 1)];
            width = refPage.width;
            height = refPage.height;
          }

          const scale = 2.0;
          final blank = img.Image(
            width: (width * scale).round(),
            height: (height * scale).round(),
          );
          img.fill(blank, color: img.ColorRgba8(255, 255, 255, 255));
          final blankPage = (
            jpegBytes: Uint8List.fromList(img.encodeJpg(blank, quality: 92)),
            width: width,
            height: height,
          );

          final pages = await _builder.renderPdfPages(pdfBytes);
          pages.insert(insertAt, blankPage);
          DebugLog.feature(_tag, 'blank page inserted', data: {'at': insertAt});
          return _builder.buildFromPageImages(pages);
        } finally {
          await document.dispose();
        }
      }, args: {'afterIndex': afterIndex});

  Future<Uint8List> mergePdfs(List<Uint8List> pdfBytesList) =>
      DebugLog.trace(_tag, 'mergePdfs', () async {
        final allPages = <({Uint8List jpegBytes, double width, double height})>[];
        for (final bytes in pdfBytesList) {
          final pages = await _builder.renderPdfPages(bytes);
          allPages.addAll(pages);
        }
        DebugLog.feature(_tag, 'merged pages', data: {'total': allPages.length});
        return _builder.buildFromPageImages(allPages);
      }, args: {'pdfCount': pdfBytesList.length});

  Future<void> splitPdf(
    Uint8List pdfBytes,
    String outputDir,
    List<({int start, int end, String name})> ranges,
  ) =>
      DebugLog.trace(_tag, 'splitPdf', () async {
        for (final range in ranges) {
          final indices = [for (var i = range.start; i <= range.end; i++) i];
          final bytes = await _builder.rebuildPdf(pdfBytes, pageOrder: indices);
          final out = '$outputDir/${range.name}';
          await File(out).writeAsBytes(bytes);
          DebugLog.feature(_tag, 'split part written', data: {'file': out});
        }
      }, args: {'outputDir': outputDir, 'ranges': ranges.length});

  Future<int> getPageCount(Uint8List pdfBytes) =>
      DebugLog.trace(_tag, 'getPageCount', () => _builder.getPageCount(pdfBytes));
}
