import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/undo_provider.dart';
import 'package:pdf_pro/features/editor/toolbar/editor_actions.dart';
import 'package:pdf_pro/models/tool_mode.dart';

class RibbonToolbar extends ConsumerWidget {
  const RibbonToolbar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(ribbonTabProvider);
    final undoStack = ref.watch(undoStackProvider);
    final toolMode = ref.watch(toolModeProvider);

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                _MenuButton(
                  label: 'File',
                  onTap: () =>
                      ref.read(ribbonTabProvider.notifier).state = RibbonTab.file,
                ),
                _MenuButton(
                  label: 'Edit',
                  onTap: () =>
                      ref.read(ribbonTabProvider.notifier).state = RibbonTab.edit,
                ),
                _MenuButton(
                  label: 'View',
                  onTap: () =>
                      ref.read(ribbonTabProvider.notifier).state = RibbonTab.view,
                ),
                _MenuButton(
                  label: 'Comment',
                  onTap: () => ref.read(ribbonTabProvider.notifier).state =
                      RibbonTab.comment,
                ),
                _MenuButton(
                  label: 'Stamp',
                  onTap: () =>
                      ref.read(ribbonTabProvider.notifier).state = RibbonTab.stamp,
                ),
                _MenuButton(
                  label: 'Page',
                  onTap: () =>
                      ref.read(ribbonTabProvider.notifier).state = RibbonTab.page,
                ),
                _MenuButton(
                  label: 'Protect',
                  onTap: () => ref.read(ribbonTabProvider.notifier).state =
                      RibbonTab.protect,
                ),
                _MenuButton(
                  label: 'Convert',
                  onTap: () => ref.read(ribbonTabProvider.notifier).state =
                      RibbonTab.convert,
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.home, size: 20),
                  tooltip: 'Home',
                  onPressed: () => Navigator.of(context).pushReplacementNamed('/'),
                ),
                IconButton(
                  icon: const Icon(Icons.settings, size: 20),
                  tooltip: 'Settings',
                  onPressed: () => Navigator.pushNamed(context, '/settings'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          SizedBox(
            height: 84,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: _buildRibbonContent(context, ref, tab, undoStack, toolMode),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRibbonContent(
    BuildContext context,
    WidgetRef ref,
    RibbonTab tab,
    undoStack,
    ToolMode toolMode,
  ) {
    final actions = EditorActions(ref, context);

    return switch (tab) {
      RibbonTab.file => Row(
          children: [
            _ToolGroup('File', [
              _RibbonBtn(Icons.folder_open, 'Open', 'Ctrl+O', actions.open),
              _RibbonBtn(Icons.save, 'Save', 'Ctrl+S', actions.save),
              _RibbonBtn(
                  Icons.save_as, 'Save As', 'Ctrl+Shift+S', actions.saveAs),
              _RibbonBtn(Icons.file_download, 'Export', '', actions.showExport),
            ]),
          ],
        ),
      RibbonTab.edit => Row(
          children: [
            _ToolGroup('Edit', [
              _RibbonBtn(Icons.undo, 'Undo', 'Ctrl+Z',
                  undoStack.canUndo ? actions.undo : null),
              _RibbonBtn(Icons.redo, 'Redo', 'Ctrl+Y',
                  undoStack.canRedo ? actions.redo : null),
              _RibbonBtn(
                Icons.document_scanner,
                'Make Searchable',
                '',
                actions.makeSearchable,
              ),
              _RibbonBtn(Icons.text_fields, 'Edit Text', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.textEdit;
              }),
              _RibbonBtn(Icons.add_box_outlined, 'Text Box', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.textBox;
              }),
            ]),
          ],
        ),
      RibbonTab.view => Row(
          children: [
            _ToolGroup('View', [
              _RibbonBtn(Icons.zoom_in, 'Zoom In', 'Ctrl++', actions.zoomIn),
              _RibbonBtn(Icons.zoom_out, 'Zoom Out', 'Ctrl+-', actions.zoomOut),
              _RibbonBtn(Icons.fit_screen, 'Fit Width', 'Ctrl+0', actions.fitWidth),
              _RibbonBtn(Icons.crop_free, 'Fit Page', '', actions.fitPage),
              _RibbonBtn(Icons.view_sidebar, 'Thumbnails', '', () {
                final v = ref.read(leftSidebarVisibleProvider);
                ref.read(leftSidebarVisibleProvider.notifier).state = !v;
              }),
              _RibbonBtn(Icons.tune, 'Properties', '', () {
                final v = ref.read(rightSidebarVisibleProvider);
                ref.read(rightSidebarVisibleProvider.notifier).state = !v;
              }),
              _RibbonBtn(Icons.comment, 'Comments', '', () {
                final v = ref.read(commentsPanelVisibleProvider);
                ref.read(commentsPanelVisibleProvider.notifier).state = !v;
              }),
            ]),
          ],
        ),
      RibbonTab.comment => Row(
          children: [
            _ToolGroup('Comment', [
              _RibbonBtn(Icons.near_me, 'Pointer', 'Esc', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.pointer;
              }, selected: toolMode == ToolMode.pointer),
              _RibbonBtn(Icons.highlight, 'Highlight', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.highlight;
              }, selected: toolMode == ToolMode.highlight),
              _RibbonBtn(Icons.format_underlined, 'Underline', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.underline;
              }),
              _RibbonBtn(Icons.strikethrough_s, 'Strike', '', () {
                ref.read(toolModeProvider.notifier).state =
                    ToolMode.strikethrough;
              }),
              _RibbonBtn(Icons.sticky_note_2, 'Note', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.note;
              }),
              _RibbonBtn(Icons.draw, 'Pencil', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.pencil;
              }),
              _RibbonBtn(Icons.crop_square, 'Rectangle', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.rectangle;
              }),
              _RibbonBtn(Icons.circle_outlined, 'Ellipse', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.ellipse;
              }),
              _RibbonBtn(Icons.show_chart, 'Line', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.line;
              }),
              _RibbonBtn(Icons.arrow_right_alt, 'Arrow', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.arrow;
              }),
              _RibbonBtn(Icons.chat_bubble_outline, 'Callout', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.callout;
              }),
              _RibbonBtn(Icons.document_scanner, 'OCR', '', actions.showOcrDialog),
            ]),
          ],
        ),
      RibbonTab.stamp => Row(
          children: [
            _ToolGroup('Stamp', [
              _RibbonBtn(Icons.approval, 'Stamps', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.stamp;
                actions.showStampPicker();
              }),
              _RibbonBtn(Icons.add_photo_alternate, 'Custom Stamp', '',
                  actions.showCreateStampDialog),
              _RibbonBtn(Icons.draw, 'Signature', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.signature;
                actions.showSignatureDialog();
              }),
            ]),
          ],
        ),
      RibbonTab.page => Row(
          children: [
            _ToolGroup('Page', [
              _RibbonBtn(Icons.add, 'Insert', '', actions.insertPage),
              _RibbonBtn(Icons.delete, 'Delete', '', actions.deletePage),
              _RibbonBtn(Icons.rotate_right, 'Rotate', '', actions.rotatePage),
              _RibbonBtn(Icons.merge, 'Merge', '', actions.mergePdfs),
              _RibbonBtn(Icons.call_split, 'Split', '', actions.splitPdf),
              _RibbonBtn(Icons.image, 'Insert Image', '', () {
                ref.read(toolModeProvider.notifier).state = ToolMode.imageInsert;
              }),
              _RibbonBtn(Icons.water_drop, 'Watermark', '', actions.showWatermarkDialog),
              _RibbonBtn(Icons.view_headline, 'Header/Footer', '',
                  actions.showHeaderFooterDialog),
              _RibbonBtn(Icons.numbers, 'Bates', '', actions.showBatesDialog),
            ]),
          ],
        ),
      RibbonTab.protect => Row(
          children: [
            _ToolGroup('Protect', [
              _RibbonBtn(Icons.lock, 'Security', '', actions.showSecurityDialog),
              _RibbonBtn(Icons.compress, 'Compress', '', actions.showCompressDialog),
            ]),
          ],
        ),
      RibbonTab.convert => Row(
          children: [
            _ToolGroup('Convert', [
              _RibbonBtn(Icons.description, 'To Word', '', () => actions.exportDocx()),
              _RibbonBtn(Icons.text_snippet, 'To Text', '', () => actions.exportText()),
              _RibbonBtn(Icons.image, 'To Images', '', () => actions.exportImages()),
              _RibbonBtn(Icons.photo_library, 'Images to PDF', '',
                  actions.importImagesToPdf),
              _RibbonBtn(Icons.article, 'Text to PDF', '', actions.importTextToPdf),
            ]),
          ],
        ),
    };
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(0, 36),
      ),
      child: Text(label),
    );
  }
}

class _ToolGroup extends StatelessWidget {
  const _ToolGroup(this.label, this.children);

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Row(children: children),
          ),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _RibbonBtn extends StatelessWidget {
  const _RibbonBtn(
    this.icon,
    this.label,
    this.shortcut,
    this.onPressed, {
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final String shortcut;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 56,
          padding: const EdgeInsets.all(4),
          decoration: selected
              ? BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(4),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20,
                  color: onPressed == null ? Colors.grey : null),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                    ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
