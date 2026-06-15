import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/models/tool_mode.dart';
import 'package:pdf_pro/services/signature_service.dart';

class SignatureDialog extends ConsumerStatefulWidget {
  const SignatureDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<SignatureDialog> createState() => _SignatureDialogState();
}

class _SignatureDialogState extends ConsumerState<SignatureDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _typeController = TextEditingController();
  final _nameController = TextEditingController();
  final _signatureKey = GlobalKey();
  final List<Offset> _points = [];
  final _signatureService = SignatureService();
  List<SavedSignature> _saved = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    await _signatureService.load();
    setState(() => _saved = _signatureService.signatures);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _typeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Signature'),
      content: SizedBox(
        width: 450,
        height: 400,
        child: Column(
          children: [
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Draw'),
                Tab(text: 'Type'),
                Tab(text: 'Saved'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildDrawTab(),
                  _buildTypeTab(),
                  _buildSavedTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saveAndPlace,
          child: const Text('Save & Place'),
        ),
      ],
    );
  }

  Widget _buildDrawTab() {
    return Column(
      children: [
        const SizedBox(height: 8),
        Expanded(
          child: RepaintBoundary(
            key: _signatureKey,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                color: Colors.white,
              ),
              child: GestureDetector(
                onPanUpdate: (d) => setState(() => _points.add(d.localPosition)),
                child: CustomPaint(
                  painter: _SignaturePainter(_points),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _points.clear()),
          child: const Text('Clear'),
        ),
      ],
    );
  }

  Widget _buildTypeTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(
            controller: _typeController,
            decoration: const InputDecoration(
              labelText: 'Type your name',
              border: OutlineInputBorder(),
            ),
            style: const TextStyle(
              fontFamily: 'Segoe Script',
              fontSize: 36,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedTab() {
    if (_saved.isEmpty) {
      return const Center(child: Text('No saved signatures'));
    }
    return ListView.builder(
      itemCount: _saved.length,
      itemBuilder: (context, index) {
        final sig = _saved[index];
        return ListTile(
          leading: SizedBox(
            width: 80,
            height: 40,
            child: Image.file(
              File(sig.imagePath),
              fit: BoxFit.contain,
            ),
          ),
          title: Text(sig.name),
          onTap: () {
            widget.ref.read(toolModeProvider.notifier).state =
                ToolMode.signature;
            Navigator.pop(context);
          },
        );
      },
    );
  }

  Future<void> _saveAndPlace() async {
    Uint8List? bytes;

    if (_tabController.index == 0 && _points.isNotEmpty) {
      final boundary = _signatureKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 2);
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) bytes = byteData.buffer.asUint8List();
      }
    } else if (_tabController.index == 1 && _typeController.text.isNotEmpty) {
      // Type signature - create simple placeholder bytes
      bytes = Uint8List(0);
    }

    if (bytes != null && _nameController.text.isNotEmpty && bytes.isNotEmpty) {
      await _signatureService.saveSignature(
        name: _nameController.text.isEmpty
            ? 'Signature ${DateTime.now().millisecondsSinceEpoch}'
            : _nameController.text,
        pngBytes: bytes,
      );
    }

    widget.ref.read(toolModeProvider.notifier).state = ToolMode.signature;
    if (mounted) Navigator.pop(context);
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
