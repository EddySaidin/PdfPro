import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/services/security_service.dart';

class SecurityDialog extends ConsumerStatefulWidget {
  const SecurityDialog({super.key, required this.ref});

  final WidgetRef ref;

  @override
  ConsumerState<SecurityDialog> createState() => _SecurityDialogState();
}

class _SecurityDialogState extends ConsumerState<SecurityDialog> {
  final _userPassword = TextEditingController();
  final _ownerPassword = TextEditingController();
  final _decryptPassword = TextEditingController();
  bool _restrictPrint = false;
  bool _restrictCopy = false;
  bool _restrictEdit = false;
  final _security = SecurityService();
  bool _qpdfAvailable = false;

  @override
  void initState() {
    super.initState();
    _checkQpdf();
  }

  Future<void> _checkQpdf() async {
    final available = await _security.isQpdfAvailable();
    setState(() => _qpdfAvailable = available);
  }

  @override
  void dispose() {
    _userPassword.dispose();
    _ownerPassword.dispose();
    _decryptPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('PDF Security'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_qpdfAvailable)
                const Card(
                  color: Color(0xFFFFF3CD),
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Place qpdf.exe in assets/qpdf/ for AES-256 encryption. '
                      'Security features require qpdf on Windows.',
                    ),
                  ),
                ),
              const Text('Encrypt PDF (AES-256)',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              TextField(
                controller: _userPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Open Password',
                  border: OutlineInputBorder(),
                ),
              ),
              TextField(
                controller: _ownerPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Permissions Password',
                  border: OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                title: const Text('Restrict Printing'),
                value: _restrictPrint,
                onChanged: (v) => setState(() => _restrictPrint = v ?? false),
              ),
              CheckboxListTile(
                title: const Text('Restrict Copying'),
                value: _restrictCopy,
                onChanged: (v) => setState(() => _restrictCopy = v ?? false),
              ),
              CheckboxListTile(
                title: const Text('Restrict Editing'),
                value: _restrictEdit,
                onChanged: (v) => setState(() => _restrictEdit = v ?? false),
              ),
              const Divider(),
              const Text('Remove Password',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              TextField(
                controller: _decryptPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current Password',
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
        ElevatedButton(onPressed: _encrypt, child: const Text('Encrypt')),
        OutlinedButton(onPressed: _decrypt, child: const Text('Remove Password')),
      ],
    );
  }

  Future<void> _encrypt() async {
    final doc = widget.ref.read(currentDocumentProvider);
    if (doc == null) return;

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Encrypted PDF',
      fileName: 'encrypted.pdf',
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (path == null) return;

    try {
      final bytes = await _security.encrypt(
        pdfBytes: doc.pdfBytes,
        inputPath: doc.filePath ?? 'input.pdf',
        outputPath: path,
        userPassword: _userPassword.text.isEmpty ? null : _userPassword.text,
        ownerPassword:
            _ownerPassword.text.isEmpty ? null : _ownerPassword.text,
        restrictPrint: _restrictPrint,
        restrictCopy: _restrictCopy,
        restrictEdit: _restrictEdit,
      );
      doc.pdfBytes = bytes;
      doc.filePath = path;
      widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF encrypted successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Encryption failed: $e')),
        );
      }
    }
  }

  Future<void> _decrypt() async {
    final doc = widget.ref.read(currentDocumentProvider);
    if (doc == null) return;

    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Decrypted PDF',
      fileName: 'decrypted.pdf',
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (path == null) return;

    try {
      final bytes = await _security.decrypt(
        pdfBytes: doc.pdfBytes,
        password: _decryptPassword.text,
        outputPath: path,
      );
      doc.pdfBytes = bytes;
      doc.filePath = path;
      widget.ref.read(currentDocumentProvider.notifier).updateDocument(doc);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password removed')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Decryption failed: $e')),
        );
      }
    }
  }
}
