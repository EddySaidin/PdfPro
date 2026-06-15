import 'dart:typed_data';
import 'dart:ui';

import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/services/python_backend_service.dart';
import 'package:pdfrx/pdfrx.dart';

/// Text found on a PDF page at a click or selection, with bounds in page-local
/// Flutter coordinates (top-left origin, same space as overlay annotations).
class DetectedPdfText {
  const DetectedPdfText({
    required this.text,
    required this.bounds,
    required this.fontSize,
    required this.fromBackend,
  });

  final String text;
  final Rect bounds;
  final double fontSize;
  final bool fromBackend;
}

/// Locates PDF text using pdfrx native layer, with Python backend (OCRmyPDF +
/// PyMuPDF) for scanned pages and full-document OCR.
class PdfTextDetectionService {
  PdfTextDetectionService(this._backend);

  static const _tag = 'TextDetect';

  final PythonBackendService _backend;

  void clearCache() {
    DebugLog.feature(_tag, 'cache cleared');
  }

  Future<DetectedPdfText?> detectAtPoint({
    required PdfDocument document,
    required int pageIndex,
    required Offset localPos,
    required Size pageSize,
    required Uint8List pdfBytes,
  }) async {
    if (pageIndex < 0 || pageIndex >= document.pages.length) return null;
    final page = document.pages[pageIndex];

    final native = await _detectNativeAtPoint(
      page: page,
      localPos: localPos,
      pageSize: pageSize,
    );
    if (native != null) {
      DebugLog.feature(_tag, 'native hit', data: {'text': native.text});
      return native;
    }

    DebugLog.feature(_tag, 'native miss, trying backend', data: {
      'page': pageIndex,
    });
    return _detectBackendAtPoint(
      pdfBytes: pdfBytes,
      page: page,
      pageIndex: pageIndex,
      localPos: localPos,
      pageSize: pageSize,
    );
  }

  Future<DetectedPdfText?> detectInRegion({
    required PdfDocument document,
    required int pageIndex,
    required Rect region,
    required Size pageSize,
    required Uint8List pdfBytes,
  }) async {
    if (pageIndex < 0 || pageIndex >= document.pages.length) return null;
    final page = document.pages[pageIndex];

    final native = await _detectNativeInRegion(
      page: page,
      region: region,
      pageSize: pageSize,
    );
    if (native != null) {
      DebugLog.feature(_tag, 'native region hit', data: {'text': native.text});
      return native;
    }

    return _detectBackendInRegion(
      pdfBytes: pdfBytes,
      page: page,
      pageIndex: pageIndex,
      region: region,
      pageSize: pageSize,
    );
  }

  Future<DetectedPdfText?> _detectNativeAtPoint({
    required PdfPage page,
    required Offset localPos,
    required Size pageSize,
  }) async {
    final pageText = await page.loadText();
    if (pageText.fullText.trim().isEmpty) return null;

    final pdfPoint = _toPdfPoint(localPos, page, pageSize);
    PdfPageTextFragment? hitFragment;
    int? hitCharIndex;

    for (final fragment in pageText.fragments) {
      if (!fragment.bounds.containsPoint(pdfPoint, margin: 4)) continue;
      hitFragment = fragment;
      for (var i = 0; i < fragment.charRects.length; i++) {
        if (fragment.charRects[i].containsPoint(pdfPoint, margin: 3)) {
          hitCharIndex = i;
          break;
        }
      }
      break;
    }

    if (hitFragment == null) return null;

    final wordRange = _wordRangeInFragment(hitFragment, hitCharIndex);
    final bounds = hitFragment.getBoundsForRange(
          start: wordRange.$1,
          end: wordRange.$2,
        ) ??
        hitFragment.bounds;

    final flutterBounds = _pdfRectToFlutter(bounds, page, pageSize).inflate(2);
    final text = hitFragment.text
        .substring(wordRange.$1, wordRange.$2)
        .trim();
    if (text.isEmpty) return null;

    return DetectedPdfText(
      text: text,
      bounds: flutterBounds,
      fontSize: _estimateFontSize(flutterBounds.height),
      fromBackend: false,
    );
  }

  Future<DetectedPdfText?> _detectNativeInRegion({
    required PdfPage page,
    required Rect region,
    required Size pageSize,
  }) async {
    final pageText = await page.loadText();
    if (pageText.fullText.trim().isEmpty) return null;

    final pdfRegion = _toPdfRect(region, page, pageSize);
    final matching = <PdfPageTextFragment>[];

    for (final fragment in pageText.fragments) {
      if (fragment.bounds.overlaps(pdfRegion)) {
        matching.add(fragment);
      }
    }
    if (matching.isEmpty) return null;

    final text = matching.map((f) => f.text).join(' ').trim();
    if (text.isEmpty) return null;

    PdfRect merged = matching.first.bounds;
    for (var i = 1; i < matching.length; i++) {
      merged = merged.merge(matching[i].bounds);
    }

    final flutterBounds = _pdfRectToFlutter(merged, page, pageSize).inflate(2);
    return DetectedPdfText(
      text: text,
      bounds: flutterBounds,
      fontSize: _estimateFontSize(flutterBounds.height),
      fromBackend: false,
    );
  }

  Future<DetectedPdfText?> _detectBackendAtPoint({
    required Uint8List pdfBytes,
    required PdfPage page,
    required int pageIndex,
    required Offset localPos,
    required Size pageSize,
  }) async {
    try {
      final pagePoint = _toPageCoords(localPos, page, pageSize);
      final hit = await _backend.textAtPoint(
        pdfBytes: pdfBytes,
        pageIndex: pageIndex,
        x: pagePoint.dx,
        y: pagePoint.dy,
      );
      if (hit == null || hit.text.trim().isEmpty) return null;
      return _backendHitToDetected(hit, page, pageSize);
    } catch (e) {
      DebugLog.feature(_tag, 'backend point detect failed', data: {
        'error': e.toString(),
      });
      return null;
    }
  }

  Future<DetectedPdfText?> _detectBackendInRegion({
    required Uint8List pdfBytes,
    required PdfPage page,
    required int pageIndex,
    required Rect region,
    required Size pageSize,
  }) async {
    try {
      final center = _toPageCoords(region.center, page, pageSize);
      final hit = await _backend.textAtPoint(
        pdfBytes: pdfBytes,
        pageIndex: pageIndex,
        x: center.dx,
        y: center.dy,
      );
      if (hit == null || hit.text.trim().isEmpty) return null;
      return _backendHitToDetected(hit, page, pageSize);
    } catch (e) {
      DebugLog.feature(_tag, 'backend region detect failed', data: {
        'error': e.toString(),
      });
      return null;
    }
  }

  DetectedPdfText _backendHitToDetected(
    BackendTextHit hit,
    PdfPage page,
    Size pageSize,
  ) {
    final flutterBounds = _backendBoundsToFlutter(hit.bounds, page, pageSize)
        .inflate(2);
    return DetectedPdfText(
      text: hit.text.trim(),
      bounds: flutterBounds,
      fontSize: hit.fontSize.clamp(8.0, 72.0),
      fromBackend: true,
    );
  }

  PdfPoint _toPdfPoint(Offset local, PdfPage page, Size pageSize) {
    final scaleX = pageSize.width / page.width;
    final scaleY = pageSize.height / page.height;
    return PdfPoint(local.dx / scaleX, page.height - local.dy / scaleY);
  }

  PdfRect _toPdfRect(Rect local, PdfPage page, Size pageSize) {
    final tl = _toPdfPoint(local.topLeft, page, pageSize);
    final br = _toPdfPoint(local.bottomRight, page, pageSize);
    return PdfRect(
      tl.x < br.x ? tl.x : br.x,
      tl.y > br.y ? tl.y : br.y,
      tl.x > br.x ? tl.x : br.x,
      tl.y < br.y ? tl.y : br.y,
    );
  }

  Offset _toPageCoords(Offset local, PdfPage page, Size pageSize) {
    final scaleX = page.width / pageSize.width;
    final scaleY = page.height / pageSize.height;
    return Offset(local.dx * scaleX, local.dy * scaleY);
  }

  Rect _pdfRectToFlutter(PdfRect rect, PdfPage page, Size pageSize) {
    return rect.toRect(page: page, scaledPageSize: pageSize);
  }

  Rect _backendBoundsToFlutter(
    BackendBounds bounds,
    PdfPage page,
    Size pageSize,
  ) {
    final scaleX = pageSize.width / page.width;
    final scaleY = pageSize.height / page.height;
    return Rect.fromLTRB(
      bounds.left * scaleX,
      bounds.top * scaleY,
      bounds.right * scaleX,
      bounds.bottom * scaleY,
    );
  }

  (int, int) _wordRangeInFragment(
    PdfPageTextFragment fragment,
    int? charIndex,
  ) {
    final text = fragment.text;
    if (text.isEmpty) return (0, 0);
    if (charIndex == null) return (0, text.length);

    var start = charIndex.clamp(0, text.length - 1);
    var end = start + 1;
    while (start > 0 && !_isBoundaryChar(text[start - 1])) {
      start--;
    }
    while (end < text.length && !_isBoundaryChar(text[end])) {
      end++;
    }
    return (start, end);
  }

  bool _isBoundaryChar(String char) {
    if (char.isEmpty) return true;
    final c = char.codeUnitAt(0);
    return c <= 32 || char == ',' || char == '.' || char == ';' || char == ':';
  }

  double _estimateFontSize(double boundsHeight) =>
      (boundsHeight * 0.82).clamp(8.0, 72.0);

  Future<List<DetectedPdfText>> findOccurrencesOnPage({
    required PdfDocument document,
    required int pageIndex,
    required String searchText,
    required Size pageSize,
    required Uint8List pdfBytes,
  }) async {
    if (pageIndex < 0 ||
        pageIndex >= document.pages.length ||
        searchText.trim().isEmpty) {
      return const [];
    }

    final page = document.pages[pageIndex];
    final native = await _findNativeOccurrences(page, pageSize, searchText);
    if (native.isNotEmpty) {
      DebugLog.feature(_tag, 'native occurrences', data: {
        'page': pageIndex,
        'count': native.length,
      });
      return native;
    }

    try {
      final hits = await _backend.findOccurrences(
        pdfBytes: pdfBytes,
        searchText: searchText,
        pageIndices: [pageIndex],
      );
      final results = hits
          .map((h) => _backendHitToDetected(h, page, pageSize))
          .toList();
      DebugLog.feature(_tag, 'backend occurrences', data: {
        'page': pageIndex,
        'count': results.length,
      });
      return results;
    } catch (e) {
      DebugLog.feature(_tag, 'backend find failed', data: {'error': e.toString()});
      return const [];
    }
  }

  Future<List<({int pageIndex, DetectedPdfText hit})>> findOccurrences({
    required PdfDocument document,
    required String searchText,
    required List<Size> pageSizes,
    required Uint8List pdfBytes,
    required List<int> pageIndices,
  }) async {
    final results = <({int pageIndex, DetectedPdfText hit})>[];
    for (final pageIndex in pageIndices) {
      if (pageIndex < 0 || pageIndex >= document.pages.length) continue;
      final hits = await findOccurrencesOnPage(
        document: document,
        pageIndex: pageIndex,
        searchText: searchText,
        pageSize: pageSizes[pageIndex],
        pdfBytes: pdfBytes,
      );
      for (final hit in hits) {
        results.add((pageIndex: pageIndex, hit: hit));
      }
    }
    return results;
  }

  Future<List<DetectedPdfText>> _findNativeOccurrences(
    PdfPage page,
    Size pageSize,
    String searchText,
  ) async {
    final pageText = await page.loadText();
    if (pageText.fullText.trim().isEmpty) return const [];

    final pattern = RegExp(RegExp.escape(searchText.trim()), caseSensitive: false);
    final results = <DetectedPdfText>[];

    await for (final match in pageText.allMatches(pattern)) {
      final flutterBounds =
          _pdfRectToFlutter(match.bounds, page, pageSize).inflate(2);
      if (flutterBounds.width < 1 || flutterBounds.height < 1) continue;
      results.add(
        DetectedPdfText(
          text: searchText.trim(),
          bounds: flutterBounds,
          fontSize: _estimateFontSize(flutterBounds.height),
          fromBackend: false,
        ),
      );
    }
    return results;
  }

  void dispose() {}
}
