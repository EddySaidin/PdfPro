import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/features/editor/comments/comments_panel.dart';
import 'package:pdf_pro/features/editor/properties/properties_panel.dart';
import 'package:pdf_pro/features/editor/shell/pdf_pro_shell.dart';
import 'package:pdf_pro/features/editor/thumbnails/thumbnail_panel.dart';
import 'package:pdf_pro/features/editor/toolbar/editor_actions.dart';
import 'package:pdf_pro/features/editor/toolbar/ribbon_toolbar.dart';
import 'package:pdf_pro/features/editor/viewer/pdf_viewer_panel.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/models/tool_mode.dart';
import 'package:pdf_pro/features/editor/text_replace_helper.dart';
import 'package:pdf_pro/services/overlay_service.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  static const _tag = 'Editor';

  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final actions = EditorActions(ref, context);

    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyO) {
      DebugLog.feature(_tag, 'shortcut: Ctrl+O');
      actions.open();
      return KeyEventResult.handled;
    }
    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyS) {
      DebugLog.feature(_tag, 'shortcut: Ctrl+S', data: {
        'saveAs': HardwareKeyboard.instance.isShiftPressed,
      });
      if (HardwareKeyboard.instance.isShiftPressed) {
        actions.saveAs();
      } else {
        actions.save();
      }
      return KeyEventResult.handled;
    }
    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyZ) {
      DebugLog.feature(_tag, 'shortcut: Ctrl+Z');
      ref.read(undoStackProvider.notifier).undo();
      return KeyEventResult.handled;
    }
    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyY) {
      DebugLog.feature(_tag, 'shortcut: Ctrl+Y');
      ref.read(undoStackProvider.notifier).redo();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      DebugLog.feature(_tag, 'shortcut: Esc → pointer');
      ref.read(toolModeProvider.notifier).state = ToolMode.pointer;
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      _editSelectedText();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.delete ||
        event.logicalKey == LogicalKeyboardKey.backspace) {
      DebugLog.feature(_tag, 'shortcut: Delete/Backspace');
      _deleteSelectedOverlay();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.pageDown) {
      _changePage(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.pageUp) {
      _changePage(-1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _editSelectedText() {
    final doc = ref.read(currentDocumentProvider);
    final selectedId = ref.read(selectedOverlayIdProvider);
    if (doc == null || selectedId == null) return;

    final item = OverlayService().getById(doc, selectedId);
    if (item == null) return;

    final editable = item.type == OverlayItemType.textBox ||
        item.type == OverlayItemType.textEdit ||
        item.type == OverlayItemType.callout ||
        item.type == OverlayItemType.note;
    if (!editable) return;

    if (item.type == OverlayItemType.textEdit) {
      TextReplaceHelper.startInlineEditForOverlay(ref: ref, item: item);
      return;
    }

    final controller = TextEditingController(text: item.text ?? '');
    showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Text'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          autofocus: true,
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
    ).then((text) {
      if (text == null || text.isEmpty) return;
      final current = OverlayService().getById(doc, selectedId);
      if (current == null) return;
      ref.read(undoStackProvider.notifier).execute(
            UpdateOverlayCommand(
              doc,
              selectedId,
              current.copyWith(text: text),
              current,
            ),
          );
    });
  }

  void _deleteSelectedOverlay() {
    DebugLog.enter(_tag, 'deleteSelectedOverlay');
    final doc = ref.read(currentDocumentProvider);
    final selectedId = ref.read(selectedOverlayIdProvider);
    if (doc == null || selectedId == null) return;

    final item = OverlayService().getById(doc, selectedId);
    if (item == null) return;

    ref.read(undoStackProvider.notifier).execute(
          RemoveOverlayCommand(doc, item),
        );
    ref.read(selectedOverlayIdProvider.notifier).state = null;
  }

  void _changePage(int delta) {
    final doc = ref.read(currentDocumentProvider);
    if (doc == null) return;
    final page = ref.read(currentPageProvider);
    ref.read(currentPageProvider.notifier).state =
        (page + delta).clamp(0, 9999);
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(currentDocumentProvider);
    if (doc == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pushReplacementNamed('/');
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    ref.listen(toolModeProvider, (prev, next) {
      DebugLog.feature('Tool', 'mode changed', data: {
        'from': prev?.name,
        'to': next.name,
      });
    });

    final leftVisible = ref.watch(leftSidebarVisibleProvider);
    final rightVisible = ref.watch(rightSidebarVisibleProvider);
    final commentsVisible = ref.watch(commentsPanelVisibleProvider);
    final currentPage = ref.watch(currentPageProvider);
    final zoom = ref.watch(zoomLevelProvider);
    final cursor = ref.watch(cursorPositionProvider);

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: PdfProShell(
        ribbon: const RibbonToolbar(),
        leftSidebar: leftVisible
            ? const SizedBox(width: 160, child: ThumbnailPanel())
            : null,
        center: PdfViewerPanel(focusNode: _focusNode),
        rightSidebar: rightVisible
            ? const SizedBox(width: 260, child: PropertiesPanel())
            : null,
        bottomPanel: commentsVisible
            ? const SizedBox(height: 180, child: CommentsPanel())
            : null,
        statusBar: _StatusBar(
          page: currentPage + 1,
          zoom: zoom,
          cursorX: cursor.x,
          cursorY: cursor.y,
          fileName: doc.displayName,
          isDirty: doc.isDirty,
          ocrApplied: doc.ocrApplied,
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.page,
    required this.zoom,
    required this.cursorX,
    required this.cursorY,
    required this.fileName,
    required this.isDirty,
    required this.ocrApplied,
  });

  final int page;
  final double zoom;
  final double cursorX;
  final double cursorY;
  final String fileName;
  final bool isDirty;
  final bool ocrApplied;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          Text(
            '${isDirty ? '● ' : ''}$fileName${ocrApplied ? ' [OCR]' : ''}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Spacer(),
          Text(
            'Page $page  |  ${(zoom * 100).round()}%  |  '
            'X: ${cursorX.toStringAsFixed(0)}  Y: ${cursorY.toStringAsFixed(0)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
