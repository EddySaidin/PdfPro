import 'dart:typed_data';

import 'package:pdf_pro/services/pdf_builder_service.dart';

enum CompressionQuality { low, medium, high }

class CompressionService {
  final _builder = PdfBuilderService();

  Future<Uint8List> compress(
    Uint8List pdfBytes,
    CompressionQuality quality,
  ) async {
    final (scale, jpegQuality) = switch (quality) {
      CompressionQuality.low => (1.0, 50),
      CompressionQuality.medium => (1.5, 75),
      CompressionQuality.high => (2.0, 90),
    };

    final pages = await _builder.renderPdfPages(
      pdfBytes,
      scale: scale,
      jpegQuality: jpegQuality,
    );
    return _builder.buildFromPageImages(pages);
  }

  Future<int> getFileSize(Uint8List bytes) async => bytes.length;
}
