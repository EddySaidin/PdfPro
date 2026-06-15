import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/commands/undo_stack.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/pdf_viewer_controller_provider.dart';
import 'package:pdf_pro/core/providers.dart';

final undoStackProvider =
    StateNotifierProvider<UndoStackNotifier, UndoStack>((ref) {
  return UndoStackNotifier(ref);
});

class UndoStackNotifier extends StateNotifier<UndoStack> {
  UndoStackNotifier(this._ref) : super(UndoStack());

  static const _tag = 'Undo';

  final Ref _ref;

  void execute(PdfCommand command) {
    DebugLog.enter(_tag, 'execute', args: {'command': command.description});
    state.execute(command);
    state = UndoStack.from(state);
    _refreshDocument();
    DebugLog.exit(_tag, 'execute', result: {
      'canUndo': state.canUndo,
      'canRedo': state.canRedo,
    });
  }

  void undo() {
    if (!state.canUndo) {
      DebugLog.warn(_tag, 'undo: stack empty');
      return;
    }
    DebugLog.enter(_tag, 'undo');
    state.undo();
    state = UndoStack.from(state);
    _refreshDocument();
    DebugLog.exit(_tag, 'undo', result: {'canUndo': state.canUndo});
  }

  void redo() {
    if (!state.canRedo) {
      DebugLog.warn(_tag, 'redo: stack empty');
      return;
    }
    DebugLog.enter(_tag, 'redo');
    state.redo();
    state = UndoStack.from(state);
    _refreshDocument();
    DebugLog.exit(_tag, 'redo', result: {'canRedo': state.canRedo});
  }

  void clear() {
    DebugLog.feature(_tag, 'clear');
    state.clear();
    state = UndoStack();
  }

  void _refreshDocument() {
    final doc = _ref.read(currentDocumentProvider);
    if (doc != null) {
      _ref.read(currentDocumentProvider.notifier).updateDocument(doc);
      _ref.read(pdfViewerControllerProvider)?.invalidate();
    }
  }
}
