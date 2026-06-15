import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/pdf_viewer_controller_provider.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/features/editor/toolbar/editor_actions.dart';
import 'package:pdf_pro/features/editor/viewer/inline_text_editor.dart';
import 'package:pdf_pro/features/editor/viewer/edit_interaction_layer.dart';
import 'package:pdf_pro/features/editor/viewer/page_overlay_layer.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/models/tool_mode.dart';

class PdfViewerPanel extends ConsumerStatefulWidget {
  const PdfViewerPanel({super.key, this.focusNode});

  final FocusNode? focusNode;

  @override
  ConsumerState<PdfViewerPanel> createState() => _PdfViewerPanelState();
}

class _PdfViewerPanelState extends ConsumerState<PdfViewerPanel> {
  static const _tag = 'Viewer';

  final _viewerController = PdfViewerController();

  PdfDocumentRef? _documentRef;
  int? _documentBytesKey;
  int _initialPageNumber = 1;
  FitMode? _lastAppliedFitMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(pdfViewerControllerProvider.notifier).state =
            _viewerController;
      }
    });
  }

  @override
  void dispose() {
    ref.read(pdfViewerControllerProvider.notifier).state = null;
    super.dispose();
  }

  void _syncDocumentRef(PdfProDocument doc) {
    final key = Object.hash(doc.pdfBytes.length, doc.pdfBytes.hashCode);
    if (_documentRef == null || _documentBytesKey != key) {
      _documentRef = PdfDocumentRefData(
        doc.pdfBytes,
        sourceName: doc.filePath ?? 'memory:$key',
      );
      _documentBytesKey = key;
      _initialPageNumber = ref.read(currentPageProvider) + 1;
      _lastAppliedFitMode = null;
    }
  }

  void _onViewerPageChanged(int? pageNumber) {
    if (pageNumber == null || pageNumber < 1) return;
    final index = pageNumber - 1;
    DebugLog.feature(_tag, 'pageChanged', data: {
      'page': pageNumber,
      'index': index,
    });
    if (ref.read(currentPageProvider) != index) {
      ref.read(currentPageProvider.notifier).state = index;
    }
  }

  void _onViewerReady(PdfDocument document, PdfViewerController controller) {
    DebugLog.feature(_tag, 'viewerReady', data: {
      'pages': document.pages.length,
    });
    final fitMode = ref.read(fitModeProvider);
    if (fitMode != FitMode.custom) {
      _applyFitMode(fitMode);
    }
  }

  void _onInteractionEnd(ScaleEndDetails details) {
    if (!_viewerController.isReady) return;
    final zoom = _viewerController.currentZoom;
    DebugLog.feature(_tag, 'interactionEnd', data: {'zoom': zoom});
    ref.read(zoomLevelProvider.notifier).state = _viewerController.currentZoom;
    ref.read(fitModeProvider.notifier).state = FitMode.custom;
  }

  List<Widget> _buildPageOverlays(
    BuildContext context,
    Rect pageRect,
    PdfPage page,
  ) {
    return [
      IgnorePointer(
        child: PageOverlayPaint(
          key: ValueKey('paint-${page.pageNumber}'),
          pageIndex: page.pageNumber - 1,
        ),
      ),
    ];
  }

  void _onRequestedPageChanged(int? previous, int next) {
    if (!_viewerController.isReady) return;
    final target = next + 1;
    DebugLog.feature(_tag, 'goToPage requested', data: {
      'from': previous,
      'to': next,
      'viewerPage': _viewerController.pageNumber,
    });
    if (_viewerController.pageNumber != target) {
      _viewerController.goToPage(pageNumber: target);
    }
  }

  void _onFitModeChanged(FitMode? previous, FitMode next) {
    if (next != FitMode.custom && next != _lastAppliedFitMode) {
      _applyFitMode(next);
    }
  }

  void _applyFitMode(FitMode fitMode) {
    if (!_viewerController.isReady) return;
    DebugLog.feature(_tag, 'applyFitMode', data: {'mode': fitMode.name});

    final pageNum = ref.read(currentPageProvider) + 1;
    final Matrix4? matrix = switch (fitMode) {
      FitMode.fitWidth =>
        _viewerController.calcMatrixFitWidthForPage(pageNumber: pageNum),
      FitMode.fitPage =>
        _viewerController.calcMatrixForFit(pageNumber: pageNum),
      FitMode.custom => null,
    };

    if (matrix != null) {
      _viewerController.goTo(matrix);
      ref.read(zoomLevelProvider.notifier).state =
          _viewerController.currentZoom;
      _lastAppliedFitMode = fitMode;
    }
  }

  PdfViewerParams _buildViewerParams(ToolMode toolMode, bool inlineEditing) {
    final editing = toolMode != ToolMode.pointer || inlineEditing;
    DebugLog.feature(_tag, 'viewerParams', data: {
      'tool': toolMode.name,
      'editing': editing,
    });
    return PdfViewerParams(
      annotationRenderingMode:
          PdfAnnotationRenderingMode.annotationAndForms,
      enableTextSelection: !editing,
      panEnabled: !editing,
      scaleEnabled: !editing,
      onPageChanged: _onViewerPageChanged,
      onViewerReady: _onViewerReady,
      onInteractionEnd: _onInteractionEnd,
      pageOverlaysBuilder: _buildPageOverlays,
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(currentDocumentProvider);
    if (doc == null) return const SizedBox.shrink();

    final currentPage = ref.watch(currentPageProvider);
    final fitMode = ref.watch(fitModeProvider);
    final toolMode = ref.watch(toolModeProvider);
    final inlineEditing = ref.watch(inlineTextEditProvider) != null;
    // Rebuild overlays when annotations change.
    ref.watch(currentDocumentProvider.select((d) => d?.overlay.items.length));

    _syncDocumentRef(doc);

    ref.listen(currentPageProvider, _onRequestedPageChanged);
    ref.listen(fitModeProvider, _onFitModeChanged);

    return PdfDocumentViewBuilder(
      documentRef: _documentRef!,
      builder: (context, document) {
        if (document == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final pageCount = document.pages.length;
        final safePage = currentPage.clamp(0, pageCount - 1);
        if (safePage != currentPage) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(currentPageProvider.notifier).state = safePage;
          });
        }

        if (fitMode != FitMode.custom &&
            fitMode != _lastAppliedFitMode &&
            _viewerController.isReady) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _applyFitMode(fitMode);
          });
        }

        return Stack(
          children: [
            PdfViewer(
              key: ValueKey(_documentBytesKey),
              _documentRef!,
              controller: _viewerController,
              initialPageNumber: _initialPageNumber,
              params: _buildViewerParams(toolMode, inlineEditing),
            ),
            EditInteractionLayer(focusNode: widget.focusNode),
            const InlineTextEditor(),
            Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _NavButton(
                    icon: Icons.chevron_left,
                    onPressed: safePage > 0
                        ? () => ref.read(currentPageProvider.notifier).state =
                            safePage - 1
                        : null,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Page ${safePage + 1} of $pageCount',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  _NavButton(
                    icon: Icons.chevron_right,
                    onPressed: safePage < pageCount - 1
                        ? () => ref.read(currentPageProvider.notifier).state =
                            safePage + 1
                        : null,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: Colors.white),
      style: IconButton.styleFrom(backgroundColor: Colors.black54),
      onPressed: onPressed,
    );
  }
}
