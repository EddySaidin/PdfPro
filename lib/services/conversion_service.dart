import 'dart:io';
import 'dart:typed_data';

import 'package:docx_creator/docx_creator.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_pro/services/pdf_builder_service.dart';
import 'package:pdfrx/pdfrx.dart' as pdfrx;

class ConversionService {
  final _builder = PdfBuilderService();

  Future<void> exportToDocx(Uint8List pdfBytes, String outputPath) async {
    final text = await _builder.extractText(pdfBytes);
    final doc = docx();
    for (final line in text.split('\n')) {
      doc.p(line);
    }
    await DocxExporter().exportToFile(doc.build(), outputPath);
  }

  Future<void> exportToText(Uint8List pdfBytes, String outputPath) async {
    final text = await _builder.extractText(pdfBytes);
    await File(outputPath).writeAsString(text);
  }

  Future<void> exportToImages(
    Uint8List pdfBytes,
    String outputDir,
    String format, {
    double dpi = 150,
  }) async {
    final document = await pdfrx.PdfDocument.openData(pdfBytes);
    try {
      final dir = Directory(outputDir);
      if (!await dir.exists()) await dir.create(recursive: true);

      final scale = dpi / 72.0;
      for (var i = 0; i < document.pages.length; i++) {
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

        final ext = format.toLowerCase() == 'jpeg' ? 'jpg' : 'png';
        final bytes = ext == 'jpg'
            ? img.encodeJpg(image, quality: 90)
            : img.encodePng(image);
        await File(p.join(outputDir, 'page_${i + 1}.$ext'))
            .writeAsBytes(bytes);
      }
    } finally {
      await document.dispose();
    }
  }

  Future<Uint8List> imagesToPdf(List<String> imagePaths) async {
    final pages = <({Uint8List jpegBytes, double width, double height})>[];
    for (final path in imagePaths) {
      final bytes = await File(path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) continue;
      final jpeg = Uint8List.fromList(img.encodeJpg(decoded, quality: 90));
      pages.add((
        jpegBytes: jpeg,
        width: decoded.width.toDouble(),
        height: decoded.height.toDouble(),
      ));
    }
    return _builder.buildFromPageImages(pages);
  }

  Future<Uint8List> textToPdf(String text) async {
    final pdfDoc = pw.Document();
    pdfDoc.addPage(
      pw.MultiPage(
        build: (context) => [
          for (final line in text.split('\n')) pw.Text(line),
        ],
      ),
    );
    return pdfDoc.save();
  }

  Future<void> exportCommentsSummary(
    List<({String author, String type, String text, int page, DateTime date})>
        comments,
    String outputPath,
  ) async {
    final pdfDoc = pw.Document();
    pdfDoc.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(level: 0, child: pw.Text('PDF Pro - Comments Summary')),
          pw.SizedBox(height: 20),
          for (final c in comments) ...[
            pw.Text(
              'Page ${c.page} | ${c.type} | ${c.author} | ${c.date}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(c.text),
            pw.Divider(),
          ],
        ],
      ),
    );
    final bytes = await pdfDoc.save();
    await File(outputPath).writeAsBytes(bytes);
  }
}
