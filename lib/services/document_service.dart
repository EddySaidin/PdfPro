import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf_pro/core/app_paths.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/models/open_pdf_option.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/services/python_backend_service.dart';
import 'package:pdf_pro/services/settings_service.dart';

class DocumentService {
  DocumentService(this._settings, {PythonBackendService? backend})
      : _backend = backend ?? PythonBackendService();

  static const _tag = 'DocumentService';

  final SettingsService _settings;
  final PythonBackendService _backend;

  Future<({String path, Uint8List bytes})?> pickPdfFile() =>
      DebugLog.trace(_tag, 'pickPdfFile', () async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
          dialogTitle: 'Open PDF',
        );
        if (result == null || result.files.single.path == null) {
          return null;
        }
        final filePath = result.files.single.path!;
        final bytes = await File(filePath).readAsBytes();
        return (path: filePath, bytes: bytes);
      });

  Future<PdfProDocument?> openFile({
    String? path,
    OpenPdfOption option = OpenPdfOption.annotate,
  }) =>
      DebugLog.trace(_tag, 'openFile', () async {
        String? filePath = path;
        Uint8List? bytes;

        if (filePath == null) {
          final picked = await pickPdfFile();
          if (picked == null) {
            DebugLog.warn(_tag, 'openFile cancelled');
            return null;
          }
          filePath = picked.path;
          bytes = picked.bytes;
        } else {
          bytes = await File(filePath).readAsBytes();
        }

        return buildDocument(
          filePath: filePath,
          bytes: bytes,
          option: option,
        );
      }, args: {'path': path, 'option': option.name});

  Future<PdfProDocument> buildDocument({
    required String filePath,
    required Uint8List bytes,
    OpenPdfOption option = OpenPdfOption.annotate,
  }) async {
    var pdfBytes = bytes;
    var ocrApplied = false;

    if (option == OpenPdfOption.withOcr) {
      DebugLog.feature(_tag, 'running OCR on open');
      pdfBytes = await _backend.makeSearchable(bytes);
      ocrApplied = true;
    }

    final overlay = await _loadSidecar(filePath);
    overlay.documentTitle = _fileName(filePath);
    await _settings.addRecentFile(filePath);

    DebugLog.feature(_tag, 'opened', data: {
      'path': filePath,
      'bytes': pdfBytes.length,
      'overlays': overlay.items.length,
      'ocrApplied': ocrApplied,
    });

    return PdfProDocument(
      filePath: filePath,
      pdfBytes: pdfBytes,
      overlay: overlay,
      ocrApplied: ocrApplied,
    );
  }

  Future<List<PdfProDocument>> pickMultiplePdfs() =>
      DebugLog.trace(_tag, 'pickMultiplePdfs', () async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
          allowMultiple: true,
          dialogTitle: 'Select PDFs to merge',
        );
        if (result == null) return [];

        final docs = <PdfProDocument>[];
        for (final file in result.files) {
          if (file.path == null) continue;
          final bytes = await File(file.path!).readAsBytes();
          docs.add(PdfProDocument(filePath: file.path, pdfBytes: bytes));
        }
        DebugLog.feature(_tag, 'picked PDFs', data: {'count': docs.length});
        return docs;
      });

  Future<String?> saveAs(PdfProDocument doc, Uint8List bytes) =>
      DebugLog.trace(_tag, 'saveAs', () async {
        final result = await FilePicker.platform.saveFile(
          dialogTitle: 'Save PDF As',
          fileName: doc.displayName.endsWith('.pdf')
              ? doc.displayName
              : '${doc.displayName}.pdf',
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );
        if (result == null) {
          DebugLog.warn(_tag, 'saveAs cancelled');
          return null;
        }
        await File(result).writeAsBytes(bytes);
        doc.filePath = result;
        doc.pdfBytes = bytes;
        doc.isDirty = false;
        await _saveSidecar(doc);
        await _settings.addRecentFile(result);
        DebugLog.feature(_tag, 'saved as', data: {'path': result});
        return result;
      }, args: {'bytes': bytes.length});

  Future<void> save(PdfProDocument doc, Uint8List bytes) =>
      DebugLog.trace(_tag, 'save', () async {
        final path = doc.filePath;
        if (path == null) {
          DebugLog.warn(_tag, 'save: no file path');
          return;
        }
        await File(path).writeAsBytes(bytes);
        doc.pdfBytes = bytes;
        doc.isDirty = false;
        await _saveSidecar(doc);
        DebugLog.feature(_tag, 'saved', data: {'path': path});
      }, args: {'bytes': bytes.length});

  Future<void> saveSidecar(PdfProDocument doc) =>
      DebugLog.trace(_tag, 'saveSidecar', () => _saveSidecar(doc));

  Future<OverlayDocument> _loadSidecar(String pdfPath) async {
    final sidecar = File(AppPaths.sidecarPathFor(pdfPath));
    if (!await sidecar.exists()) {
      DebugLog.feature(_tag, 'no sidecar', data: {'pdf': pdfPath});
      return OverlayDocument();
    }
    try {
      final overlay =
          OverlayDocument.fromJsonString(await sidecar.readAsString());
      DebugLog.feature(_tag, 'sidecar loaded', data: {
        'items': overlay.items.length,
      });
      return overlay;
    } catch (e) {
      DebugLog.error(_tag, '_loadSidecar', e);
      return OverlayDocument();
    }
  }

  Future<void> _saveSidecar(PdfProDocument doc) async {
    if (doc.filePath == null) return;
    final sidecar = File(AppPaths.sidecarPathFor(doc.filePath!));
    await sidecar.writeAsString(doc.overlay.toJsonString());
    DebugLog.feature(_tag, 'sidecar saved', data: {
      'items': doc.overlay.items.length,
    });
  }

  String _fileName(String path) => path.split(RegExp(r'[\\/]')).last;
}
