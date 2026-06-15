import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/pdf_viewer_controller_provider.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/features/editor/inline_text_edit_coords.dart';
import 'package:pdf_pro/features/editor/text_replace_helper.dart';
import 'package:pdf_pro/widgets/text_replace_dialog.dart';

/// In-place text editor positioned over detected PDF text.
class InlineTextEditor extends ConsumerStatefulWidget {
  const InlineTextEditor({super.key});

  @override
  ConsumerState<InlineTextEditor> createState() => _InlineTextEditorState();
}

class _InlineTextEditorState extends ConsumerState<InlineTextEditor> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  TextReplaceScope _scope = TextReplaceScope.single;
  bool _committing = false;
  String? _loadedSessionKey;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _sessionKey(InlineTextEditSession session) =>
      '${session.pageIndex}_${session.pageBounds}_${session.overlayItemId}';

  void _setupForSession(InlineTextEditSession session) {
    final key = _sessionKey(session);
    if (_loadedSessionKey == key) return;
    _loadedSessionKey = key;
    _scope = TextReplaceScope.single;
    _controller.text = session.initialText;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    });
  }

  Future<void> _cancel() async {
    if (_committing) return;
    _loadedSessionKey = null;
    ref.read(inlineTextEditProvider.notifier).state = null;
  }

  Future<void> _commit(InlineTextEditSession session) async {
    if (_committing) return;
    final replacement = _controller.text;
    if (replacement.trim().isEmpty) {
      await _cancel();
      return;
    }

    if (session.overlayItemId != null) {
      if (replacement == session.initialText) {
        await _cancel();
        return;
      }
      _committing = true;
      await TextReplaceHelper.updateExisting(
        ref: ref,
        overlayId: session.overlayItemId!,
        replacementText: replacement,
      );
      if (mounted) {
        _loadedSessionKey = null;
        ref.read(inlineTextEditProvider.notifier).state = null;
      }
      return;
    }

    if (replacement == session.originalText &&
        _scope == TextReplaceScope.single) {
      await _cancel();
      return;
    }

    _committing = true;
    final settings = ref.read(settingsServiceProvider);
    final author = session.author ?? await settings.userName;

    if (!mounted) return;

    await TextReplaceHelper.apply(
      ref: ref,
      context: context,
      author: author,
      pageIndex: session.pageIndex,
      result: TextReplaceResult(
        originalText: session.originalText,
        replacementText: replacement,
        scope: _scope,
      ),
      primaryHit: session.detectedHit,
      fallbackBounds: session.pageBounds,
      fontSize: session.fontSize,
      color: ref.read(activeColorProvider),
    );

    if (mounted) {
      _loadedSessionKey = null;
      ref.read(inlineTextEditProvider.notifier).state = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(inlineTextEditProvider);
    final detecting = ref.watch(inlineTextDetectingProvider);
    final controller = ref.watch(pdfViewerControllerProvider);

    if (detecting) {
      return const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Text('Detecting text...'),
              ],
            ),
          ),
        ),
      );
    }

    if (session == null || controller == null || !controller.isReady) {
      return const SizedBox.shrink();
    }

    _setupForSession(session);

    return ValueListenableBuilder<Matrix4>(
      valueListenable: controller,
      builder: (context, _, __) {
        var viewerRect = pageBoundsToViewerRect(
          pageBounds: session.pageBounds,
          pageIndex: session.pageIndex,
          controller: controller,
        );

        if (viewerRect.width < 48) {
          viewerRect = Rect.fromLTWH(
            viewerRect.left,
            viewerRect.top,
            48,
            viewerRect.height,
          );
        }
        if (viewerRect.height < 20) {
          viewerRect = Rect.fromLTWH(
            viewerRect.left,
            viewerRect.top,
            viewerRect.width,
            20,
          );
        }

        final fontSize = (viewerRect.height * 0.78).clamp(10.0, 48.0);
        final showReplaceAll = session.overlayItemId == null &&
            session.originalText.trim().length >= 2;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => _commit(session),
                behavior: HitTestBehavior.translucent,
              ),
            ),
            Positioned(
              left: viewerRect.left,
              top: viewerRect.top,
              width: viewerRect.width,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      constraints: BoxConstraints(
                        minHeight: viewerRect.height,
                      ),
                      color: Colors.white,
                      child: Focus(
                        onKeyEvent: (node, event) {
                          if (event is KeyDownEvent &&
                              event.logicalKey == LogicalKeyboardKey.escape) {
                            _cancel();
                            return KeyEventResult.handled;
                          }
                          if (event is KeyDownEvent &&
                              event.logicalKey == LogicalKeyboardKey.enter &&
                              !HardwareKeyboard.instance.isShiftPressed) {
                            _commit(session);
                            return KeyEventResult.handled;
                          }
                          return KeyEventResult.ignored;
                        },
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          style: TextStyle(
                            fontSize: fontSize,
                            color: Colors.black,
                            height: 1.1,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            isDense: true,
                          ),
                          maxLines: null,
                          minLines: 1,
                          onSubmitted: (_) => _commit(session),
                        ),
                      ),
                    ),
                    if (showReplaceAll)
                      Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHigh,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Wrap(
                          spacing: 4,
                          children: [
                            _ScopeChip(
                              label: 'This',
                              selected: _scope == TextReplaceScope.single,
                              onTap: () => setState(
                                () => _scope = TextReplaceScope.single,
                              ),
                            ),
                            _ScopeChip(
                              label: 'Page',
                              selected:
                                  _scope == TextReplaceScope.currentPage,
                              onTap: () => setState(
                                () => _scope = TextReplaceScope.currentPage,
                              ),
                            ),
                            _ScopeChip(
                              label: 'All',
                              selected:
                                  _scope == TextReplaceScope.entireDocument,
                              onTap: () => setState(
                                () =>
                                    _scope = TextReplaceScope.entireDocument,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primaryContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ),
    );
  }
}
