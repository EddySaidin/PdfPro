import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/pdf_viewer_controller_provider.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/features/stamps/create_stamp_dialog.dart';
import 'package:pdf_pro/features/stamps/stamp_picker_dialog.dart';
import 'package:pdf_pro/features/watermarks/bates_dialog.dart';
import 'package:pdf_pro/features/watermarks/header_footer_dialog.dart';
import 'package:pdf_pro/features/watermarks/security_dialog.dart';
import 'package:pdf_pro/features/watermarks/watermark_dialog.dart';
import 'package:pdf_pro/models/open_pdf_option.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/models/tool_mode.dart';
import 'package:pdf_pro/services/conversion_service.dart';
import 'package:pdf_pro/services/document_service.dart';
import 'package:pdf_pro/services/flatten_service.dart';
import 'package:pdf_pro/services/overlay_service.dart';
import 'package:pdf_pro/services/page_service.dart';
import 'package:pdf_pro/widgets/compress_dialog.dart';
import 'package:pdf_pro/widgets/export_dialog.dart';
import 'package:pdf_pro/widgets/open_document_dialog.dart';
import 'package:pdf_pro/widgets/signature_dialog.dart';

class EditorActions {
  EditorActions(this.ref, this.context);

  static const _tag = 'EditorActions';

  final WidgetRef ref;
  final BuildContext context;

  DocumentService get _documents => ref.read(documentServiceProvider);
  PageService get _pages => PageService();
  FlattenService get _flatten => FlattenService();
  ConversionService get _conversion => ConversionService();

  PdfProDocument? get _doc => ref.read(currentDocumentProvider);

  Future<bool> _ensureBackend() async {
    if (ref.read(backendReadyProvider)) return true;
    final ok = await ref.read(backendProcessServiceProvider).ensureRunning();
    ref.read(backendReadyProvider.notifier).state = ok;
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Python OCR backend unavailable. Run: pip install -r backend/requirements.txt',
          ),
        ),
      );
    }
    return ok;
  }

  Future<void> open() => DebugLog.trace(_tag, 'open', () async {
        if (!context.mounted) return;

        final picked = await _documents.pickPdfFile();
        if (picked == null || !context.mounted) return;

        final option = await showOpenDocumentDialog(context);
        if (option == null || !context.mounted) return;

        if (option == OpenPdfOption.withOcr) {
          if (!await _ensureBackend() || !context.mounted) return;
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => const AlertDialog(
              title: Text('Recognizing Text'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(),
                  SizedBox(height: 12),
                  Text('OCRmyPDF is adding a searchable text layer...'),
                ],
              ),
            ),
          );
        }

        PdfProDocument doc;
        try {
          doc = await _documents.buildDocument(
            filePath: picked.path,
            bytes: picked.bytes,
            option: option,
          );
        } catch (e) {
          if (option == OpenPdfOption.withOcr && context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to open: $e')),
            );
          }
          return;
        }

        if (option == OpenPdfOption.withOcr && context.mounted) {
          Navigator.of(context, rootNavigator: true).pop();
        }

        if (!context.mounted) {
          DebugLog.warn(_tag, 'open cancelled or unmounted');
          return;
        }
        ref.read(currentDocumentProvider.notifier).setDocument(doc);
        ref.read(currentPageProvider.notifier).state = 0;
        ref.read(undoStackProvider.notifier).clear();
        ref.read(pdfTextDetectionServiceProvider).clearCache();
        DebugLog.feature(_tag, 'document opened', data: {
          'file': doc.displayName,
          'ocrApplied': doc.ocrApplied,
        });
      });

  Future<void> save() => DebugLog.trace(_tag, 'save', () async {
        final doc = _doc;
        if (doc == null) {
          DebugLog.warn(_tag, 'save: no document');
          return;
        }
        if (doc.filePath == null) {
          await saveAs();
          return;
        }

        final bytes = await _flatten.flatten(doc);
        await _documents.save(doc, bytes);
        doc.pdfBytes = bytes;
        doc.overlay.items.clear();
        doc.isDirty = false;
        ref.read(undoStackProvider.notifier).clear();
        ref.read(currentDocumentProvider.notifier).updateDocument(doc);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Document saved')),
          );
        }
        DebugLog.feature(_tag, 'saved', data: {'path': doc.filePath});
      });

  Future<void> saveAs() => DebugLog.trace(_tag, 'saveAs', () async {
        final doc = _doc;
        if (doc == null) return;
        final bytes = await _flatten.flatten(doc);
        final path = await _documents.saveAs(doc, bytes);
        if (path != null) {
          doc.pdfBytes = bytes;
          doc.overlay.items.clear();
          doc.isDirty = false;
          ref.read(undoStackProvider.notifier).clear();
          ref.read(currentDocumentProvider.notifier).updateDocument(doc);
          DebugLog.feature(_tag, 'saved as', data: {'path': path});
        }
      });

  void undo() => DebugLog.traceSync(_tag, 'undo', () {
        ref.read(undoStackProvider.notifier).undo();
      });

  void redo() => DebugLog.traceSync(_tag, 'redo', () {
        ref.read(undoStackProvider.notifier).redo();
      });

  void zoomIn() => DebugLog.traceSync(_tag, 'zoomIn', () {
        final controller = ref.read(pdfViewerControllerProvider);
        if (controller != null && controller.isReady) {
          controller.zoomUp();
          final scale = controller.currentZoom;
          ref.read(zoomLevelProvider.notifier).state = scale;
          ref.read(fitModeProvider.notifier).state = FitMode.custom;
          DebugLog.feature(_tag, 'zoomIn', data: {'scale': scale});
        } else {
          final z = ref.read(zoomLevelProvider);
          ref.read(zoomLevelProvider.notifier).state =
              (z * 1.2).clamp(0.25, 5.0);
        }
      });

  void zoomOut() => DebugLog.traceSync(_tag, 'zoomOut', () {
        final controller = ref.read(pdfViewerControllerProvider);
        if (controller != null && controller.isReady) {
          controller.zoomDown();
          final scale = controller.currentZoom;
          ref.read(zoomLevelProvider.notifier).state = scale;
          ref.read(fitModeProvider.notifier).state = FitMode.custom;
          DebugLog.feature(_tag, 'zoomOut', data: {'scale': scale});
        } else {
          final z = ref.read(zoomLevelProvider);
          ref.read(zoomLevelProvider.notifier).state =
              (z / 1.2).clamp(0.25, 5.0);
        }
      });

  void fitWidth() => DebugLog.traceSync(_tag, 'fitWidth', () {
        ref.read(fitModeProvider.notifier).state = FitMode.fitWidth;
      });

  void fitPage() => DebugLog.traceSync(_tag, 'fitPage', () {
        ref.read(fitModeProvider.notifier).state = FitMode.fitPage;
      });

  Future<void> insertPage() => DebugLog.trace(_tag, 'insertPage', () async {
        final doc = _doc;
        if (doc == null) return;
        final page = ref.read(currentPageProvider);
        doc.pdfBytes = await _pages.insertBlankPage(doc.pdfBytes, page);
        OverlayService().remapPagesAfterInsert(doc, page + 1);
        doc.isDirty = true;
        ref.read(currentDocumentProvider.notifier).updateDocument(doc);
        DebugLog.feature(_tag, 'page inserted', data: {'afterIndex': page});
      });

  Future<void> deletePage() => DebugLog.trace(_tag, 'deletePage', () async {
        final doc = _doc;
        if (doc == null) return;
        final page = ref.read(currentPageProvider);
        final count = await _pages.getPageCount(doc.pdfBytes);
        if (count <= 1) {
          DebugLog.warn(_tag, 'cannot delete last page');
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Cannot delete the last page')),
            );
          }
          return;
        }
        doc.pdfBytes = await _pages.deletePage(doc.pdfBytes, page);
        OverlayService().remapPagesAfterDelete(doc, page);
        doc.isDirty = true;
        final newCount = await _pages.getPageCount(doc.pdfBytes);
        ref.read(currentPageProvider.notifier).state =
            page.clamp(0, newCount - 1);
        ref.read(currentDocumentProvider.notifier).updateDocument(doc);
        DebugLog.feature(_tag, 'page deleted', data: {
          'index': page,
          'newCount': newCount,
        });
      });

  Future<void> rotatePage() => DebugLog.trace(_tag, 'rotatePage', () async {
        final doc = _doc;
        if (doc == null) return;
        final page = ref.read(currentPageProvider);
        doc.pdfBytes = await _pages.rotatePage(doc.pdfBytes, page, 90);
        doc.isDirty = true;
        ref.read(currentDocumentProvider.notifier).updateDocument(doc);
        DebugLog.feature(_tag, 'page rotated', data: {'index': page});
      });

  Future<void> mergePdfs() => DebugLog.trace(_tag, 'mergePdfs', () async {
        final docs = await _documents.pickMultiplePdfs();
        if (docs.isEmpty) return;
        final bytes =
            await _pages.mergePdfs(docs.map((d) => d.pdfBytes).toList());
        final doc = PdfProDocument(pdfBytes: bytes);
        ref.read(currentDocumentProvider.notifier).setDocument(doc);
        DebugLog.feature(_tag, 'merged', data: {'count': docs.length});
      });

  Future<void> splitPdf() => DebugLog.trace(_tag, 'splitPdf', () async {
        final doc = _doc;
        if (doc == null) return;
        final outputDir = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'Select output folder for split PDFs',
        );
        if (outputDir == null) return;
        final count = await _pages.getPageCount(doc.pdfBytes);
        if (count < 2) {
          DebugLog.warn(_tag, 'split requires 2+ pages', data: {'count': count});
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('PDF must have at least 2 pages to split'),
              ),
            );
          }
          return;
        }
        final mid = count ~/ 2;
        await _pages.splitPdf(doc.pdfBytes, outputDir, [
          (start: 0, end: mid - 1, name: 'part1.pdf'),
          (start: mid, end: count - 1, name: 'part2.pdf'),
        ]);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PDF split into 2 files')),
          );
        }
        DebugLog.feature(_tag, 'split complete', data: {'dir': outputDir});
      });

  void showExport() => DebugLog.traceSync(_tag, 'showExport', () {
        showDialog(context: context, builder: (_) => ExportDialog(ref: ref));
      });

  void showOcrDialog() => DebugLog.traceSync(_tag, 'showOcrDialog', () {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('OCR & Text Editing'),
            content: const Text(
              'PdfPro uses a Python backend (OCRmyPDF + PyMuPDF) for Acrobat-style OCR.\n\n'
              '• Open with OCR — recognize text on scanned PDFs\n'
              '• Make Searchable — OCR the current document\n'
              '• Edit Text — click words to replace (uses searchable layer)',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      });

  Future<void> makeSearchable() =>
      DebugLog.trace(_tag, 'makeSearchable', () async {
        final doc = _doc;
        if (doc == null) return;
        if (!await _ensureBackend()) return;

        if (context.mounted) {
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => const AlertDialog(
              title: Text('Recognizing Text'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Adding searchable text layer to this PDF...'),
                ],
              ),
            ),
          );
        }

        try {
          final backend = ref.read(pythonBackendServiceProvider);
          final newBytes = await backend.makeSearchable(doc.pdfBytes);
          doc.pdfBytes = newBytes;
          doc.ocrApplied = true;
          doc.isDirty = true;
          ref.read(pdfTextDetectionServiceProvider).clearCache();
          ref.read(currentDocumentProvider.notifier).updateDocument(doc);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('PDF is now searchable (OCR complete)')),
            );
          }
        } catch (e) {
          DebugLog.error(_tag, 'makeSearchable', e);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('OCR failed: $e')),
            );
          }
        } finally {
          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }
        }
      });

  void showStampPicker() => DebugLog.traceSync(_tag, 'showStampPicker', () {
        showDialog(
          context: context,
          builder: (_) => StampPickerDialog(ref: ref),
        );
      });

  void showCreateStampDialog() =>
      DebugLog.traceSync(_tag, 'showCreateStampDialog', () {
        showDialog(
          context: context,
          builder: (_) => CreateStampDialog(ref: ref),
        );
      });

  void showSignatureDialog() => DebugLog.traceSync(_tag, 'showSignatureDialog', () {
        showDialog(
          context: context,
          builder: (_) => SignatureDialog(ref: ref),
        );
      });

  void showWatermarkDialog() => DebugLog.traceSync(_tag, 'showWatermarkDialog', () {
        showDialog(context: context, builder: (_) => WatermarkDialog(ref: ref));
      });

  void showHeaderFooterDialog() =>
      DebugLog.traceSync(_tag, 'showHeaderFooterDialog', () {
        showDialog(
          context: context,
          builder: (_) => HeaderFooterDialog(ref: ref),
        );
      });

  void showBatesDialog() => DebugLog.traceSync(_tag, 'showBatesDialog', () {
        showDialog(context: context, builder: (_) => BatesDialog(ref: ref));
      });

  void showSecurityDialog() => DebugLog.traceSync(_tag, 'showSecurityDialog', () {
        showDialog(context: context, builder: (_) => SecurityDialog(ref: ref));
      });

  void showCompressDialog() => DebugLog.traceSync(_tag, 'showCompressDialog', () {
        showDialog(context: context, builder: (_) => CompressDialog(ref: ref));
      });

  Future<void> exportDocx() => DebugLog.trace(_tag, 'exportDocx', () async {
        final doc = _doc;
        if (doc == null) return;
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Export to Word',
          fileName: '${doc.displayName.replaceAll('.pdf', '')}.docx',
          type: FileType.custom,
          allowedExtensions: ['docx'],
        );
        if (path == null) return;
        try {
          if (ref.read(backendReadyProvider)) {
            final bytes =
                await ref.read(pythonBackendServiceProvider).toDocx(doc.pdfBytes);
            await File(path).writeAsBytes(bytes);
          } else {
            await _conversion.exportToDocx(doc.pdfBytes, path);
          }
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Exported to Word (.docx)')),
            );
          }
          DebugLog.feature(_tag, 'exported docx', data: {'path': path});
        } catch (e) {
          DebugLog.error(_tag, 'exportDocx', e);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Export failed: $e')),
            );
          }
        }
      });

  Future<void> exportText() => DebugLog.trace(_tag, 'exportText', () async {
        final doc = _doc;
        if (doc == null) return;
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Export to Text',
          fileName: '${doc.displayName.replaceAll('.pdf', '')}.txt',
          type: FileType.custom,
          allowedExtensions: ['txt'],
        );
        if (path == null) return;
        await _conversion.exportToText(doc.pdfBytes, path);
        DebugLog.feature(_tag, 'exported text', data: {'path': path});
      });

  Future<void> exportImages() => DebugLog.trace(_tag, 'exportImages', () async {
        final doc = _doc;
        if (doc == null) return;
        final dir = await FilePicker.platform.getDirectoryPath(
          dialogTitle: 'Select folder for exported images',
        );
        if (dir == null) return;
        await _conversion.exportToImages(doc.pdfBytes, dir, 'png');
        DebugLog.feature(_tag, 'exported images', data: {'dir': dir});
      });

  Future<void> importImagesToPdf() =>
      DebugLog.trace(_tag, 'importImagesToPdf', () async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          allowMultiple: true,
        );
        if (result == null) return;
        final paths =
            result.files.map((f) => f.path).whereType<String>().toList();
        final bytes = await _conversion.imagesToPdf(paths);
        final doc = PdfProDocument(pdfBytes: bytes);
        ref.read(currentDocumentProvider.notifier).setDocument(doc);
        DebugLog.feature(_tag, 'images imported', data: {'count': paths.length});
      });

  Future<void> importTextToPdf() =>
      DebugLog.trace(_tag, 'importTextToPdf', () async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['txt'],
        );
        if (result == null || result.files.single.path == null) return;
        final text = await result.files.single.xFile.readAsString();
        final bytes = await _conversion.textToPdf(text);
        final doc = PdfProDocument(pdfBytes: bytes);
        ref.read(currentDocumentProvider.notifier).setDocument(doc);
        DebugLog.feature(_tag, 'text imported', data: {'chars': text.length});
      });
}

final fitModeProvider = StateProvider<FitMode>((ref) => FitMode.custom);
