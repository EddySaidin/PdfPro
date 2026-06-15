import 'dart:typed_data';

import 'package:pdf_pro/models/overlay_item.dart';

class PdfProDocument {
  PdfProDocument({
    this.filePath,
    required this.pdfBytes,
    OverlayDocument? overlay,
    this.password,
    this.ocrApplied = false,
  }) : overlay = overlay ?? OverlayDocument();

  String? filePath;
  Uint8List pdfBytes;
  OverlayDocument overlay;
  String? password;
  bool isDirty = false;
  int currentPage = 0;

  /// True when this file was opened or processed with OCRmyPDF.
  bool ocrApplied;

  String get displayName {
    if (filePath == null) return 'Untitled';
    return filePath!.split(RegExp(r'[\\/]')).last;
  }

  PdfProDocument copyWith({
    String? filePath,
    Uint8List? pdfBytes,
    OverlayDocument? overlay,
    String? password,
    bool? isDirty,
    int? currentPage,
    bool? ocrApplied,
  }) {
    final doc = PdfProDocument(
      filePath: filePath ?? this.filePath,
      pdfBytes: pdfBytes ?? Uint8List.fromList(this.pdfBytes),
      overlay: overlay ?? this.overlay.copyWith(),
      password: password ?? this.password,
      ocrApplied: ocrApplied ?? this.ocrApplied,
    );
    doc.isDirty = isDirty ?? this.isDirty;
    doc.currentPage = currentPage ?? this.currentPage;
    return doc;
  }
}
