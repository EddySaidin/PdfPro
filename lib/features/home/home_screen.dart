import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/models/open_pdf_option.dart';
import 'package:pdf_pro/models/pdf_pro_document.dart';
import 'package:pdf_pro/widgets/open_document_dialog.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<String> _recentFiles = [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final files = await ref.read(settingsServiceProvider).recentFiles;
    if (mounted) setState(() => _recentFiles = files);
  }

  Future<void> _openFile([String? path]) async {
    DebugLog.feature('Home', 'openFile', data: {'path': path});
    if (!mounted) return;

    final documents = ref.read(documentServiceProvider);
    final picked = path != null
        ? (path: path, bytes: await File(path).readAsBytes())
        : await documents.pickPdfFile();
    if (picked == null || !mounted) return;

    final option = await showOpenDocumentDialog(context);
    if (option == null || !mounted) return;

    if (option == OpenPdfOption.withOcr) {
      final backendReady = ref.read(backendReadyProvider);
      if (!backendReady) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Python OCR backend is not running. See README to install backend/requirements.txt',
              ),
            ),
          );
        }
        return;
      }

      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const AlertDialog(
            title: Text('Recognizing Text'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(),
                SizedBox(height: 12),
                Text('OCRmyPDF is adding a searchable text layer...'),
              ],
            ),
          ),
        );
      }
    }

    PdfProDocument doc;
    try {
      doc = await documents.buildDocument(
        filePath: picked.path,
        bytes: picked.bytes,
        option: option,
      );
    } catch (e) {
      if (mounted && option == OpenPdfOption.withOcr) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open PDF: $e')),
        );
      }
      return;
    }

    if (option == OpenPdfOption.withOcr && mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    if (!mounted) return;
    ref.read(currentDocumentProvider.notifier).setDocument(doc);
    ref.read(currentPageProvider.notifier).state = 0;
    ref.read(pdfTextDetectionServiceProvider).clearCache();
    await Navigator.of(context).pushNamed('/editor');
    await _loadRecent();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backendReady = ref.watch(backendReadyProvider);

    return Scaffold(
      body: Column(
        children: [
          Container(
            color: theme.appBarTheme.backgroundColor,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Row(
              children: [
                Icon(Icons.picture_as_pdf,
                    color: theme.colorScheme.primary, size: 32),
                const SizedBox(width: 12),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Icon(
                  backendReady ? Icons.cloud_done : Icons.cloud_off,
                  color: backendReady ? Colors.greenAccent : Colors.orangeAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  backendReady ? 'OCR backend ready' : 'OCR backend offline',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(width: 16),
                TextButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/settings'),
                  icon: const Icon(Icons.settings, color: Colors.white70),
                  label: const Text('Settings',
                      style: TextStyle(color: Colors.white70)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Professional PDF Editor',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Open, edit, annotate, stamp, sign, and secure your PDF documents.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 40),
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        alignment: WrapAlignment.center,
                        children: [
                          _ActionCard(
                            icon: Icons.folder_open,
                            label: 'Open PDF',
                            subtitle: 'Ctrl+O',
                            onTap: () => _openFile(),
                          ),
                          _ActionCard(
                            icon: Icons.merge,
                            label: 'Merge PDFs',
                            subtitle: 'Combine files',
                            onTap: () async {
                              final docs =
                                  await ref.read(documentServiceProvider).pickMultiplePdfs();
                              if (docs.isEmpty || !mounted) return;
                              ref
                                  .read(currentDocumentProvider.notifier)
                                  .setDocument(docs.first);
                              await Navigator.pushNamed(context, '/editor');
                            },
                          ),
                          _ActionCard(
                            icon: Icons.settings,
                            label: 'Settings',
                            subtitle: 'Preferences',
                            onTap: () =>
                                Navigator.pushNamed(context, '/settings'),
                          ),
                        ],
                      ),
                      if (_recentFiles.isNotEmpty) ...[
                        const SizedBox(height: 48),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Recent Files',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: ListView.builder(
                            itemCount: _recentFiles.length,
                            itemBuilder: (context, index) {
                              final path = _recentFiles[index];
                              final name = path.split(RegExp(r'[\\/]')).last;
                              return ListTile(
                                leading: const Icon(Icons.picture_as_pdf),
                                title: Text(name),
                                subtitle: Text(path,
                                    maxLines: 1, overflow: TextOverflow.ellipsis),
                                onTap: () => _openFile(path),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: theme.dividerColor.withValues(alpha: 0.3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'PDF Pro v${AppConstants.appVersion} — PDF Pro is a trademark of PDF Pro Software.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 160,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            Text(subtitle,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
