import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/features/editor/inline_text_edit_coords.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/models/tool_mode.dart';
import 'package:pdf_pro/services/backend_process_service.dart';
import 'package:pdf_pro/services/document_service.dart';
import 'package:pdf_pro/services/pdf_text_detection_service.dart';
import 'package:pdf_pro/services/python_backend_service.dart';
import 'package:pdf_pro/services/settings_service.dart';

final settingsServiceProvider = Provider<SettingsService>((ref) {
  return SettingsService();
});

final backendProcessServiceProvider = Provider<BackendProcessService>((ref) {
  final service = BackendProcessService();
  ref.onDispose(service.dispose);
  return service;
});

final pythonBackendServiceProvider = Provider<PythonBackendService>((ref) {
  return PythonBackendService();
});

final backendReadyProvider = StateProvider<bool>((ref) => false);

final documentServiceProvider = Provider<DocumentService>((ref) {
  return DocumentService(
    ref.read(settingsServiceProvider),
    backend: ref.read(pythonBackendServiceProvider),
  );
});

final currentDocumentProvider =
    StateNotifierProvider<DocumentNotifier, PdfProDocument?>((ref) {
  return DocumentNotifier();
});

class DocumentNotifier extends StateNotifier<PdfProDocument?> {
  DocumentNotifier() : super(null);

  static const _tag = 'Document';

  void setDocument(PdfProDocument? doc) {
    DebugLog.feature(_tag, 'setDocument', data: {
      'name': doc?.displayName,
      'bytes': doc?.pdfBytes.length,
      'overlays': doc?.overlay.items.length,
    });
    state = doc;
  }

  void updateDocument(PdfProDocument doc) {
    DebugLog.feature(_tag, 'updateDocument', data: {
      'name': doc.displayName,
      'dirty': doc.isDirty,
      'overlays': doc.overlay.items.length,
      'bytes': doc.pdfBytes.length,
    });
    state = doc.copyWith(
      isDirty: doc.isDirty,
      pdfBytes: doc.pdfBytes,
      overlay: doc.overlay.copyWith(),
      ocrApplied: doc.ocrApplied,
    );
  }

  void markDirty() {
    if (state != null) {
      DebugLog.feature(_tag, 'markDirty');
      state!.isDirty = true;
      state = state!.copyWith();
    }
  }
}

final toolModeProvider = StateProvider<ToolMode>((ref) => ToolMode.pointer);

final selectedOverlayIdProvider = StateProvider<String?>((ref) => null);

final currentPageProvider = StateProvider<int>((ref) => 0);

final zoomLevelProvider = StateProvider<double>((ref) => 1.0);

final ribbonTabProvider = StateProvider<RibbonTab>((ref) => RibbonTab.file);

final leftSidebarVisibleProvider = StateProvider<bool>((ref) => true);

final rightSidebarVisibleProvider = StateProvider<bool>((ref) => true);

final commentsPanelVisibleProvider = StateProvider<bool>((ref) => false);

final cursorPositionProvider =
    StateProvider<({double x, double y})>((ref) => (x: 0, y: 0));

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

final selectedStampProvider = StateProvider<String?>((ref) => null);

final activeColorProvider = StateProvider<int>((ref) => 0xFFFFFF00);

final strokeWidthProvider = StateProvider<double>((ref) => 2.0);

/// Live in-progress annotation drag state for per-page overlay painting.
class EditDragState {
  const EditDragState({
    required this.pageIndex,
    required this.dragStart,
    required this.dragCurrent,
    this.stroke = const [],
  });

  final int pageIndex;
  final Offset dragStart;
  final Offset dragCurrent;
  final List<Offset> stroke;
}

final editDragStateProvider = StateProvider<EditDragState?>((ref) => null);

/// Live bounds preview while dragging a selected overlay in pointer mode.
class OverlayMovePreview {
  const OverlayMovePreview({required this.itemId, required this.bounds});

  final String itemId;
  final Rect bounds;
}

final overlayMovePreviewProvider =
    StateProvider<OverlayMovePreview?>((ref) => null);

final pdfTextDetectionServiceProvider =
    Provider<PdfTextDetectionService>((ref) {
  final service = PdfTextDetectionService(ref.read(pythonBackendServiceProvider));
  ref.onDispose(service.dispose);
  return service;
});

final inlineTextEditProvider =
    StateProvider<InlineTextEditSession?>((ref) => null);

final inlineTextDetectingProvider = StateProvider<bool>((ref) => false);
