import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

/// Shared PDF viewer controller for zoom/navigation from toolbar actions.
final pdfViewerControllerProvider =
    StateProvider<PdfViewerController?>((ref) => null);
