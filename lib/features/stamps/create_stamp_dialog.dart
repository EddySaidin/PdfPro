import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/services/remove_bg_service.dart';

class CreateStampDialog extends ConsumerStatefulWidget {
  const CreateStampDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<CreateStampDialog> createState() => _CreateStampDialogState();
}

class _CreateStampDialogState extends ConsumerState<CreateStampDialog> {
  Uint8List? _originalBytes;
  Uint8List? _processedBytes;
  String? _originalPath;
  bool _processing = false;
  String? _error;
  final _nameController = TextEditingController();
  final _categoryController = TextEditingController(text: 'Custom');
  final _removeBg = RemoveBgService();
  late final StampService _stampService;

  @override
  void initState() {
    super.initState();
    _stampService = StampService(ref.read(settingsServiceProvider));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'bmp', 'webp'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() {
      _originalPath = result.files.single.path;
      _originalBytes = File(_originalPath!).readAsBytesSync();
      _processedBytes = null;
      _error = null;
    });

    await _processBackground();
  }

  Future<void> _pickTransparentPng() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() {
      _originalPath = result.files.single.path;
      _originalBytes = File(_originalPath!).readAsBytesSync();
      _processedBytes = _originalBytes;
      _error = null;
    });
  }

  Future<void> _processBackground() async {
    if (_originalBytes == null) return;
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final settings = ref.read(settingsServiceProvider);
      final apiKey = await settings.removeBgApiKey;
      final result = await _removeBg.removeBackground(
        imageBytes: _originalBytes!,
        apiKey: apiKey,
        filename: _originalPath?.split(RegExp(r'[\\/]')).last ?? 'image.png',
      );
      setState(() => _processedBytes = result);
    } on RemoveBgException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _processing = false);
    }
  }

  Future<void> _save() async {
    if (_processedBytes == null || _nameController.text.isEmpty) return;

    await _stampService.saveCustomStamp(
      name: _nameController.text,
      categoryName: _categoryController.text,
      pngBytes: _processedBytes!,
    );

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create Custom Stamp'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image),
                    label: const Text('Select Image'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _pickTransparentPng,
                    icon: const Icon(Icons.layers_clear),
                    label: const Text('Use Transparent PNG'),
                  ),
                ],
              ),
              if (_processing)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: const TextStyle(color: Colors.red)),
                ),
              if (_originalBytes != null || _processedBytes != null) ...[
                const SizedBox(height: 16),
                const Text('Before / After Preview'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _PreviewBox(
                        label: 'Before',
                        bytes: _originalBytes,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PreviewBox(
                        label: 'After',
                        bytes: _processedBytes,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Stamp Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _processedBytes != null ? _save : null,
          child: const Text('Save Stamp'),
        ),
      ],
    );
  }
}

class _PreviewBox extends StatelessWidget {
  const _PreviewBox({required this.label, this.bytes});

  final String label;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label),
        Container(
          height: 120,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey),
            color: Colors.grey.shade200,
          ),
          child: bytes != null
              ? Image.memory(bytes!, fit: BoxFit.contain)
              : const Center(child: Text('—')),
        ),
      ],
    );
  }
}
