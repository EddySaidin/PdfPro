/// How to open a PDF from the home screen or File menu.
enum OpenPdfOption {
  /// View and annotate; use Edit Text with backend OCR when needed.
  annotate,

  /// Run OCRmyPDF on open so text is searchable/editable immediately.
  withOcr,
}
