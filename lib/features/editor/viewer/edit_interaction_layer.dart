import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/pdf_viewer_controller_provider.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/models/tool_mode.dart';
import 'package:pdf_pro/features/editor/inline_text_edit_coords.dart';
import 'package:pdf_pro/features/editor/text_replace_helper.dart';
import 'package:pdf_pro/services/overlay_service.dart';
import 'package:pdf_pro/services/pdf_text_detection_service.dart';
import 'package:pdf_pro/services/remove_bg_service.dart';
import 'package:uuid/uuid.dart';

/// Captures pointer input over the PDF viewer and routes it to the correct page.
class EditInteractionLayer extends ConsumerStatefulWidget {
  const EditInteractionLayer({super.key, this.focusNode});

  final FocusNode? focusNode;

  @override
  ConsumerState<EditInteractionLayer> createState() =>
      _EditInteractionLayerState();
}

class _EditInteractionLayerState extends ConsumerState<EditInteractionLayer> {
  static const _tag = 'Edit';

  final _overlayService = OverlayService();
  final _uuid = const Uuid();

  // Creation drag state
  int? _activePageIndex;
  Offset? _dragStart;
  Offset? _dragCurrent;
  List<Offset> _currentStroke = [];

  // Pointer mode: move / select
  bool _pointerCaptured = false;
  String? _movingItemId;
  int? _movingPageIndex;
  Offset? _moveGrabOffset;
  Rect? _moveStartBounds;
  OverlayItem? _moveStartItem;
  DateTime? _lastTapTime;
  String? _lastTapItemId;

  @override
  Widget build(BuildContext context) {
    final toolMode = ref.watch(toolModeProvider);
    final inlineEditing = ref.watch(inlineTextEditProvider) != null;
    final editing = toolMode != ToolMode.pointer || inlineEditing;

    return Listener(
      behavior: (_pointerCaptured || editing)
          ? HitTestBehavior.opaque
          : HitTestBehavior.translucent,
      onPointerSignal: _forwardScrollToViewer,
      onPointerDown: (e) => _onPointerDown(e.localPosition, toolMode),
      onPointerUp: (e) => _onPointerUp(e.localPosition, toolMode),
      onPointerMove: (e) => _onPointerMove(e.localPosition, toolMode),
      child: const SizedBox.expand(),
    );
  }

  void _requestEditorFocus() {
    widget.focusNode?.requestFocus();
  }

  void _forwardScrollToViewer(PointerSignalEvent event) {
    ref.read(pdfViewerControllerProvider)?.handlePointerSignalEvent(event);
  }

  ({int pageIndex, Offset localPos})? _resolvePage(Offset viewerLocal) {
    final controller = ref.read(pdfViewerControllerProvider);
    if (controller == null || !controller.isReady) return null;

    final hit = controller.getPdfPageHitTestResult(
      viewerLocal,
      useDocumentLayoutCoordinates: false,
    );
    if (hit == null) return null;

    final pageRect = controller.layout.pageLayouts[hit.page.pageNumber - 1];
    final localPos =
        hit.offset.toOffset(page: hit.page, scaledPageSize: pageRect.size);
    return (pageIndex: hit.page.pageNumber - 1, localPos: localPos);
  }

  Rect _normalizeRect(Rect r) {
    return Rect.fromPoints(
      Offset(r.left < r.right ? r.left : r.right,
          r.top < r.bottom ? r.top : r.bottom),
      Offset(r.left > r.right ? r.left : r.right,
          r.top > r.bottom ? r.top : r.bottom),
    );
  }

  Rect _effectiveBounds(Rect raw, ToolMode mode) {
    final normalized = _normalizeRect(raw);
    if (normalized.width >= 8 && normalized.height >= 8) {
      return normalized;
    }
    final center = normalized.center;
    return switch (mode) {
      ToolMode.textBox => Rect.fromCenter(
          center: center, width: 200, height: 60),
      ToolMode.callout => Rect.fromCenter(
          center: center, width: 180, height: 70),
      ToolMode.note => Rect.fromCenter(
          center: center, width: 160, height: 80),
      ToolMode.textEdit => Rect.fromCenter(
          center: center, width: 200, height: 32),
      _ => normalized.width < 4 && normalized.height < 4
          ? Rect.fromCenter(center: center, width: 80, height: 40)
          : normalized,
    };
  }

  void _clearCreationDrag() {
    _activePageIndex = null;
    _dragStart = null;
    _dragCurrent = null;
    _currentStroke = [];
    ref.read(editDragStateProvider.notifier).state = null;
  }

  void _clearMoveDrag() {
    _movingItemId = null;
    _movingPageIndex = null;
    _moveGrabOffset = null;
    _moveStartBounds = null;
    _moveStartItem = null;
    ref.read(overlayMovePreviewProvider.notifier).state = null;
    if (_pointerCaptured) {
      setState(() => _pointerCaptured = false);
    }
  }

  void _updateCreationPreview() {
    if (_activePageIndex == null ||
        _dragStart == null ||
        _dragCurrent == null) {
      ref.read(editDragStateProvider.notifier).state = null;
      return;
    }
    ref.read(editDragStateProvider.notifier).state = EditDragState(
      pageIndex: _activePageIndex!,
      dragStart: _dragStart!,
      dragCurrent: _dragCurrent!,
      stroke: List.from(_currentStroke),
    );
  }

  bool _isTextEditable(OverlayItem item) =>
      item.type == OverlayItemType.textBox ||
      item.type == OverlayItemType.textEdit ||
      item.type == OverlayItemType.callout ||
      item.type == OverlayItemType.note;

  Future<void> _editOverlayText(OverlayItem item) async {
    TextReplaceHelper.startInlineEditForOverlay(ref: ref, item: item);
  }

  void _onPointerDown(Offset viewerPos, ToolMode mode) {
    _requestEditorFocus();
    DebugLog.feature(_tag, 'pointerDown', data: {'tool': mode.name});

    final resolved = _resolvePage(viewerPos);
    if (resolved == null) return;

    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;

    if (mode == ToolMode.pointer) {
      final hit = _overlayService.hitTest(
        doc,
        resolved.pageIndex,
        resolved.localPos,
      );

      if (hit != null) {
        ref.read(selectedOverlayIdProvider.notifier).state = hit.id;

        final now = DateTime.now();
        final isDoubleTap = _lastTapItemId == hit.id &&
            _lastTapTime != null &&
            now.difference(_lastTapTime!) < const Duration(milliseconds: 400);

        if (isDoubleTap && _isTextEditable(hit)) {
          _editOverlayText(hit);
          _lastTapTime = null;
          _lastTapItemId = null;
          return;
        }

        _lastTapTime = now;
        _lastTapItemId = hit.id;

        _movingItemId = hit.id;
        _movingPageIndex = resolved.pageIndex;
        _moveStartBounds = hit.bounds;
        _moveStartItem = hit.copyWith(bounds: hit.bounds);
        _moveGrabOffset = resolved.localPos - hit.bounds.topLeft;
        setState(() => _pointerCaptured = true);

        DebugLog.feature(_tag, 'select+move start', data: {'id': hit.id});
      } else {
        ref.read(selectedOverlayIdProvider.notifier).state = null;
        _lastTapTime = null;
        _lastTapItemId = null;
        DebugLog.feature(_tag, 'selection cleared');
      }
      return;
    }

    _activePageIndex = resolved.pageIndex;
    _dragStart = resolved.localPos;
    _dragCurrent = resolved.localPos;
    _currentStroke =
        mode == ToolMode.pencil ? [resolved.localPos] : const [];
    _updateCreationPreview();
  }

  void _onPointerMove(Offset viewerPos, ToolMode mode) {
    if (mode == ToolMode.pointer) {
      if (_movingItemId == null ||
          _moveGrabOffset == null ||
          _moveStartBounds == null) {
        return;
      }
      final resolved = _resolvePage(viewerPos);
      if (resolved == null || resolved.pageIndex != _movingPageIndex) return;

      final newBounds = Rect.fromLTWH(
        resolved.localPos.dx - _moveGrabOffset!.dx,
        resolved.localPos.dy - _moveGrabOffset!.dy,
        _moveStartBounds!.width,
        _moveStartBounds!.height,
      );
      ref.read(overlayMovePreviewProvider.notifier).state =
          OverlayMovePreview(itemId: _movingItemId!, bounds: newBounds);
      return;
    }

    if (_dragStart == null) return;

    final resolved = _resolvePage(viewerPos);
    if (resolved == null || resolved.pageIndex != _activePageIndex) return;

    _dragCurrent = resolved.localPos;
    if (mode == ToolMode.pencil) {
      _currentStroke = [..._currentStroke, resolved.localPos];
    }
    _updateCreationPreview();
  }

  Future<void> _onPointerUp(Offset viewerPos, ToolMode mode) async {
    if (mode == ToolMode.pointer) {
      await _finishPointerUp(viewerPos);
      return;
    }

    DebugLog.enter(_tag, 'pointerUp', args: {'tool': mode.name});

    final doc = ref.read(currentDocumentProvider);
    if (doc == null) {
      _clearCreationDrag();
      return;
    }

    final pageIndex = _activePageIndex;
    final resolved = _resolvePage(viewerPos);
    final pos = resolved?.localPos ?? _dragCurrent ?? _dragStart;
    if (pageIndex == null || pos == null) {
      _clearCreationDrag();
      return;
    }

    if (_dragStart == null &&
        mode != ToolMode.stamp &&
        mode != ToolMode.signature &&
        mode != ToolMode.imageInsert) {
      _clearCreationDrag();
      return;
    }

    final settings = ref.read(settingsServiceProvider);
    final author = await settings.userName;
    if (!mounted) return;

    final color = ref.read(activeColorProvider);
    final strokeWidth = ref.read(strokeWidthProvider);
    final id = _uuid.v4();
    final start = _dragStart ?? pos;

    OverlayItem? item;
    final rawBounds = Rect.fromPoints(start, pos);
    final bounds = _effectiveBounds(rawBounds, mode);
    final minSize = rawBounds.width.abs() < 4 && rawBounds.height.abs() < 4;

    switch (mode) {
      case ToolMode.highlight:
        if (!minSize) {
          item = OverlayItem(
            id: id,
            type: OverlayItemType.highlight,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
            opacity: 0.4,
          );
        }
      case ToolMode.underline:
        if (!minSize) {
          item = OverlayItem(
            id: id,
            type: OverlayItemType.underline,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
          );
        }
      case ToolMode.strikethrough:
        if (!minSize) {
          item = OverlayItem(
            id: id,
            type: OverlayItemType.strikethrough,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
          );
        }
      case ToolMode.note:
        item = await _showTextDialog(
          pageIndex,
          author,
          bounds,
          OverlayItemType.note,
          title: 'Add Note',
          hint: 'Enter comment...',
          maxLines: 4,
        );
      case ToolMode.pencil:
        if (_currentStroke.length >= 2) {
          item = OverlayItem(
            id: id,
            type: OverlayItemType.freehand,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
            strokeWidth: strokeWidth,
            points: List.from(_currentStroke),
          );
        }
      case ToolMode.rectangle:
        if (!minSize) {
          item = OverlayItem(
            id: id,
            type: OverlayItemType.rectangle,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
            strokeWidth: strokeWidth,
          );
        }
      case ToolMode.ellipse:
        if (!minSize) {
          item = OverlayItem(
            id: id,
            type: OverlayItemType.ellipse,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
            strokeWidth: strokeWidth,
          );
        }
      case ToolMode.line:
      case ToolMode.arrow:
        if (!minSize) {
          item = OverlayItem(
            id: id,
            type: mode == ToolMode.arrow
                ? OverlayItemType.arrow
                : OverlayItemType.line,
            pageIndex: pageIndex,
            bounds: _normalizeRect(rawBounds),
            author: author,
            color: color,
            strokeWidth: strokeWidth,
          );
        }
      case ToolMode.textBox:
        item = await _showTextDialog(
          pageIndex,
          author,
          bounds,
          OverlayItemType.textBox,
          title: 'Text Box',
          hint: 'Enter text...',
        );
      case ToolMode.textEdit:
        final useRegion =
            !minSize && rawBounds.width.abs() > 24 && rawBounds.height.abs() > 12;
        DetectedPdfText? detected;
        ref.read(inlineTextDetectingProvider.notifier).state = true;
        try {
          detected = await _detectExistingText(
            pageIndex: pageIndex,
            localPos: pos,
            region: _normalizeRect(rawBounds),
            useRegion: useRegion,
          );
        } catch (e) {
          DebugLog.feature(_tag, 'text detect failed', data: {'error': '$e'});
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Text detection failed: $e')),
            );
          }
        } finally {
          ref.read(inlineTextDetectingProvider.notifier).state = false;
        }

        if (detected == null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No text found. Click on text or drag a box over it.',
              ),
            ),
          );
        }

        final editBounds = detected?.bounds ?? bounds;
        TextReplaceHelper.startInlineEdit(
          ref: ref,
          session: InlineTextEditSession(
            pageIndex: pageIndex,
            pageBounds: editBounds,
            originalText: detected?.text ?? '',
            initialText: detected?.text ?? '',
            fontSize: detected?.fontSize ?? 14,
            detectedHit: detected,
            author: author,
          ),
        );
        _clearCreationDrag();
        DebugLog.exit(_tag, 'pointerUp');
        return;
      case ToolMode.callout:
        item = await _showTextDialog(
          pageIndex,
          author,
          bounds,
          OverlayItemType.callout,
          title: 'Callout',
        );
      case ToolMode.stamp:
        await _placeStamp(pageIndex, pos, author);
      case ToolMode.signature:
        await _placeSignature(pageIndex, pos, author);
      case ToolMode.imageInsert:
        await _insertImage(pageIndex, pos, author);
      default:
        break;
    }

    if (item != null) {
      DebugLog.feature(_tag, 'annotation created', data: {
        'type': item.type.name,
        'page': item.pageIndex,
      });
      ref.read(undoStackProvider.notifier).execute(
            AddOverlayCommand(doc, item),
          );
      ref.read(selectedOverlayIdProvider.notifier).state = item.id;
    }

    _clearCreationDrag();
    DebugLog.exit(_tag, 'pointerUp');
  }

  Future<void> _finishPointerUp(Offset viewerPos) async {
    final doc = ref.read(currentDocumentProvider);
    final preview = ref.read(overlayMovePreviewProvider);

    if (doc != null &&
        _movingItemId != null &&
        _moveStartItem != null &&
        preview != null &&
        preview.bounds != _moveStartBounds) {
      final current = _overlayService.getById(doc, _movingItemId!);
      if (current != null) {
        DebugLog.feature(_tag, 'move committed', data: {'id': _movingItemId});
        ref.read(undoStackProvider.notifier).execute(
              UpdateOverlayCommand(
                doc,
                _movingItemId!,
                current.copyWith(bounds: preview.bounds),
                _moveStartItem!,
              ),
            );
      }
    }

    _clearMoveDrag();
  }

  Future<DetectedPdfText?> _detectExistingText({
    required int pageIndex,
    required Offset localPos,
    required Rect region,
    required bool useRegion,
  }) async {
    final controller = ref.read(pdfViewerControllerProvider);
    final doc = ref.read(currentDocumentProvider);
    if (controller == null || !controller.isReady || doc == null) {
      return null;
    }

    if (pageIndex < 0 || pageIndex >= controller.layout.pageLayouts.length) {
      return null;
    }

    final pageSize = controller.layout.pageLayouts[pageIndex].size;
    final service = ref.read(pdfTextDetectionServiceProvider);

    return controller.useDocument<DetectedPdfText?>((document) async {
      if (useRegion) {
        return service.detectInRegion(
          document: document,
          pageIndex: pageIndex,
          region: region,
          pageSize: pageSize,
          pdfBytes: doc.pdfBytes,
        );
      }
      return service.detectAtPoint(
        document: document,
        pageIndex: pageIndex,
        localPos: localPos,
        pageSize: pageSize,
        pdfBytes: doc.pdfBytes,
      );
    });
  }

  Future<OverlayItem?> _showTextDialog(
    int pageIndex,
    String author,
    Rect bounds,
    OverlayItemType type, {
    String title = 'Enter Text',
    String hint = 'Enter text...',
    String initialText = '',
    int maxLines = 3,
    double fontSize = 12,
  }) async {
    final controller = TextEditingController(text: initialText);
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: maxLines,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (text == null || text.isEmpty) return null;
    return OverlayItem(
      id: _uuid.v4(),
      type: type,
      pageIndex: pageIndex,
      bounds: bounds,
      author: author,
      text: text,
      color: ref.read(activeColorProvider),
      fontSize: type == OverlayItemType.textEdit ? fontSize : 12,
    );
  }

  Future<void> _placeStamp(int pageIndex, Offset pos, String author) async {
    final stampId = ref.read(selectedStampProvider);
    if (stampId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select a stamp from the Stamp menu first'),
          ),
        );
      }
      return;
    }
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;

    final stampService = StampService(ref.read(settingsServiceProvider));
    await stampService.loadCustomStamps();
    final stamp = stampService.findById(stampId);
    final stampText = stamp?.template != null
        ? await stampService.resolveTemplate(stamp!.template)
        : stamp?.label ?? 'STAMP';

    final item = OverlayItem(
      id: _uuid.v4(),
      type: OverlayItemType.stamp,
      pageIndex: pageIndex,
      bounds: Rect.fromCenter(center: pos, width: 150, height: 60),
      author: author,
      stampId: stampId,
      text: stampText,
      color: stamp?.color ?? ref.read(activeColorProvider),
      opacity: await ref.read(settingsServiceProvider).defaultStampOpacity,
    );
    ref.read(undoStackProvider.notifier).execute(AddOverlayCommand(doc, item));
  }

  Future<void> _placeSignature(int pageIndex, Offset pos, String author) async {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;
    final item = OverlayItem(
      id: _uuid.v4(),
      type: OverlayItemType.signature,
      pageIndex: pageIndex,
      bounds: Rect.fromCenter(center: pos, width: 200, height: 80),
      author: author,
      text: 'Signature',
    );
    ref.read(undoStackProvider.notifier).execute(AddOverlayCommand(doc, item));
  }

  Future<void> _insertImage(int pageIndex, Offset pos, String author) async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null || result.files.single.path == null) return;

    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;

    final item = OverlayItem(
      id: _uuid.v4(),
      type: OverlayItemType.image,
      pageIndex: pageIndex,
      bounds: Rect.fromCenter(center: pos, width: 200, height: 150),
      author: author,
      imagePath: result.files.single.path,
    );
    ref.read(undoStackProvider.notifier).execute(AddOverlayCommand(doc, item));
  }
}
