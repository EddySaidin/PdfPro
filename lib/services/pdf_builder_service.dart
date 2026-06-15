import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as pdfrx;

/// Builds PDF bytes by rendering pages with pdfrx and embedding as images.
class PdfBuilderService {
  Future<Uint8List> buildFromPageImages(
    List<({Uint8List jpegBytes, double width, double height})> pages,
  ) async {
    final doc = pw.Document();
    for (final page in pages) {
      final image = pw.MemoryImage(page.jpegBytes);
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(page.width, page.height),
          build: (context) => pw.Center(
            child: pw.Image(image, fit: pw.BoxFit.fill),
          ),
        ),
      );
    }
    return doc.save();
  }

  Future<List<({Uint8List jpegBytes, double width, double height})>>
      renderPdfPages(
    Uint8List pdfBytes, {
    double scale = 2.0,
    int jpegQuality = 92,
    List<int>? pageIndices,
  }) async {
    final document = await pdfrx.PdfDocument.openData(pdfBytes);
    try {
      final indices = pageIndices ??
          List.generate(document.pages.length, (i) => i);
      final results = <({Uint8List jpegBytes, double width, double height})>[];

      for (final i in indices) {
        if (i < 0 || i >= document.pages.length) continue;
        final page = document.pages[i];
        final rendered = await page.render(
          fullWidth: page.width * scale,
          fullHeight: page.height * scale,
        );
        if (rendered == null) continue;

        final image = img.Image.fromBytes(
          width: rendered.width,
          height: rendered.height,
          bytes: rendered.pixels.buffer,
          numChannels: 4,
          order: img.ChannelOrder.rgba,
        );
        results.add((
          jpegBytes: Uint8List.fromList(img.encodeJpg(image, quality: jpegQuality)),
          width: page.width,
          height: page.height,
        ));
      }
      return results;
    } finally {
      await document.dispose();
    }
  }

  /// Renders a single PDF page to JPEG bytes for OCR or image pipelines.
  Future<Uint8List?> renderPageJpeg(
    Uint8List pdfBytes, {
    required int pageIndex,
    double scale = 2.0,
    int jpegQuality = 92,
  }) async {
    final pages = await renderPdfPages(
      pdfBytes,
      scale: scale,
      jpegQuality: jpegQuality,
      pageIndices: [pageIndex],
    );
    return pages.isEmpty ? null : pages.first.jpegBytes;
  }

  Future<Uint8List> rebuildPdf(
    Uint8List pdfBytes, {
    List<int>? pageOrder,
    double scale = 2.0,
    int jpegQuality = 92,
  }) async {
    final document = await pdfrx.PdfDocument.openData(pdfBytes);
    try {
      final order = pageOrder ??
          List.generate(document.pages.length, (i) => i);
      final pages = await renderPdfPages(
        pdfBytes,
        scale: scale,
        jpegQuality: jpegQuality,
        pageIndices: order,
      );
      return buildFromPageImages(pages);
    } finally {
      await document.dispose();
    }
  }

  Future<int> getPageCount(Uint8List pdfBytes) async {
    final document = await pdfrx.PdfDocument.openData(pdfBytes);
    try {
      return document.pages.length;
    } finally {
      await document.dispose();
    }
  }

  Future<String> extractText(Uint8List pdfBytes) async {
    final document = await pdfrx.PdfDocument.openData(pdfBytes);
    try {
      final buffer = StringBuffer();
      for (var i = 0; i < document.pages.length; i++) {
        buffer.writeln('--- Page ${i + 1} ---');
        buffer.writeln(await document.pages[i].loadText());
        buffer.writeln();
      }
      return buffer.toString();
    } finally {
      await document.dispose();
    }
  }
}
