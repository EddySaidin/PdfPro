import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/models/overlay_item.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';

abstract class PdfCommand {
  String get description;
  void execute();
  void undo();
}

class AddOverlayCommand implements PdfCommand {
  AddOverlayCommand(this.document, this.item);

  final PdfProDocument document;
  final OverlayItem item;

  @override
  String get description => 'Add ${item.type.name}';

  @override
  void execute() {
    document.overlay.items.add(item);
    document.isDirty = true;
  }

  @override
  void undo() {
    document.overlay.items.removeWhere((i) => i.id == item.id);
    document.isDirty = true;
  }
}

class RemoveOverlayCommand implements PdfCommand {
  RemoveOverlayCommand(this.document, this.item);

  final PdfProDocument document;
  final OverlayItem item;
  OverlayItem? _removed;

  @override
  String get description => 'Remove ${item.type.name}';

  @override
  void execute() {
    final index = document.overlay.items.indexWhere((i) => i.id == item.id);
    if (index >= 0) {
      _removed = document.overlay.items.removeAt(index);
      document.isDirty = true;
    }
  }

  @override
  void undo() {
    if (_removed != null) {
      document.overlay.items.add(_removed!);
      document.isDirty = true;
    }
  }
}

class UpdateOverlayCommand implements PdfCommand {
  UpdateOverlayCommand(this.document, this.itemId, this.newItem, this.oldItem);

  final PdfProDocument document;
  final String itemId;
  final OverlayItem newItem;
  final OverlayItem oldItem;

  @override
  String get description => 'Update overlay';

  @override
  void execute() {
    final index = document.overlay.items.indexWhere((i) => i.id == itemId);
    if (index >= 0) {
      document.overlay.items[index] = newItem;
      document.isDirty = true;
    }
  }

  @override
  void undo() {
    final index = document.overlay.items.indexWhere((i) => i.id == itemId);
    if (index >= 0) {
      document.overlay.items[index] = oldItem;
      document.isDirty = true;
    }
  }
}

class CompoundCommand implements PdfCommand {
  CompoundCommand(this.commands, {this.description = 'Multiple changes'});

  final List<PdfCommand> commands;
  @override
  final String description;

  @override
  void execute() {
    for (final command in commands) {
      command.execute();
    }
  }

  @override
  void undo() {
    for (final command in commands.reversed) {
      command.undo();
    }
  }
}

class ReorderPagesCommand implements PdfCommand {
  ReorderPagesCommand(this.onReorder, this.oldOrder, this.newOrder);

  final void Function(List<int> order) onReorder;
  final List<int> oldOrder;
  final List<int> newOrder;

  @override
  String get description => 'Reorder pages';

  @override
  void execute() => onReorder(newOrder);

  @override
  void undo() => onReorder(oldOrder);
}

class UndoStack {
  UndoStack({
    List<PdfCommand>? undoList,
    List<PdfCommand>? redoList,
  })  : _undo = undoList ?? [],
        _redo = redoList ?? [];

  final List<PdfCommand> _undo;
  final List<PdfCommand> _redo;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  UndoStack.from(UndoStack other)
      : _undo = List.from(other._undo),
        _redo = List.from(other._redo);

  void execute(PdfCommand command) {
    command.execute();
    _undo.add(command);
    _redo.clear();
    if (_undo.length > AppConstants.undoStackMaxSize) {
      _undo.removeAt(0);
    }
  }

  void undo() {
    if (_undo.isEmpty) return;
    final command = _undo.removeLast();
    command.undo();
    _redo.add(command);
  }

  void redo() {
    if (_redo.isEmpty) return;
    final command = _redo.removeLast();
    command.execute();
    _undo.add(command);
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }
}
