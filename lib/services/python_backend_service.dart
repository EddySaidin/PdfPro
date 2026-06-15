import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/debug_log.dart';

/// HTTP client for the local Python OCR/PDF processing server.
class PythonBackendService {
  PythonBackendService({String? baseUrl})
      : baseUrl = baseUrl ?? 'http://127.0.0.1:${AppConstants.backendPort}';

  static const _tag = 'PythonBackend';

  final String baseUrl;

  Future<bool> isHealthy() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/health'))
          .timeout(const Duration(seconds: 2));
      if (response.statusCode != 200) return false;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List> makeSearchable(
    Uint8List pdfBytes, {
    String language = 'eng',
  }) async {
    DebugLog.feature(_tag, 'makeSearchable', data: {'bytes': pdfBytes.length});
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/pdf/make-searchable'),
    )
      ..fields['language'] = language
      ..files.add(
        http.MultipartFile.fromBytes('file', pdfBytes, filename: 'input.pdf'),
      );

    final streamed = await request.send().timeout(const Duration(minutes: 10));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw Exception(_errorDetail(response));
    }
    return response.bodyBytes;
  }

  Future<BackendTextHit?> textAtPoint({
    required Uint8List pdfBytes,
    required int pageIndex,
    required double x,
    required double y,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/pdf/text-at-point'),
    )
      ..fields['page_index'] = '$pageIndex'
      ..fields['x'] = '$x'
      ..fields['y'] = '$y'
      ..files.add(
        http.MultipartFile.fromBytes('file', pdfBytes, filename: 'input.pdf'),
      );

    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw Exception(_errorDetail(response));
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final hit = body['hit'];
    if (hit == null) return null;
    return BackendTextHit.fromJson(hit as Map<String, dynamic>);
  }

  Future<List<BackendTextHit>> findOccurrences({
    required Uint8List pdfBytes,
    required String searchText,
    List<int>? pageIndices,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/pdf/find-occurrences'),
    )
      ..fields['search_text'] = searchText
      ..fields['page_indices'] =
          pageIndices?.map((i) => '$i').join(',') ?? ''
      ..files.add(
        http.MultipartFile.fromBytes('file', pdfBytes, filename: 'input.pdf'),
      );

    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw Exception(_errorDetail(response));
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['occurrences'] as List<dynamic>? ?? const [];
    return list
        .map((e) => BackendTextHit.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Uint8List> toDocx(Uint8List pdfBytes) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/pdf/to-docx'),
    )..files.add(
        http.MultipartFile.fromBytes('file', pdfBytes, filename: 'input.pdf'),
      );

    final streamed = await request.send().timeout(const Duration(minutes: 5));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw Exception(_errorDetail(response));
    }
    return response.bodyBytes;
  }

  String _errorDetail(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['detail']?.toString() ?? response.body;
    } catch (_) {
      return response.body.isNotEmpty
          ? response.body
          : 'HTTP ${response.statusCode}';
    }
  }
}

class BackendTextHit {
  const BackendTextHit({
    required this.text,
    required this.bounds,
    required this.fontSize,
    this.pageIndex = 0,
    required this.pageWidth,
    required this.pageHeight,
  });

  final String text;
  final BackendBounds bounds;
  final double fontSize;
  final int pageIndex;
  final double pageWidth;
  final double pageHeight;

  factory BackendTextHit.fromJson(Map<String, dynamic> json) {
    return BackendTextHit(
      text: json['text'] as String? ?? '',
      bounds: BackendBounds.fromJson(
        json['bounds'] as Map<String, dynamic>? ?? const {},
      ),
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 12,
      pageIndex: json['pageIndex'] as int? ?? 0,
      pageWidth: (json['pageWidth'] as num?)?.toDouble() ?? 0,
      pageHeight: (json['pageHeight'] as num?)?.toDouble() ?? 0,
    );
  }
}

class BackendBounds {
  const BackendBounds({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  factory BackendBounds.fromJson(Map<String, dynamic> json) {
    return BackendBounds(
      left: (json['left'] as num?)?.toDouble() ?? 0,
      top: (json['top'] as num?)?.toDouble() ?? 0,
      right: (json['right'] as num?)?.toDouble() ?? 0,
      bottom: (json['bottom'] as num?)?.toDouble() ?? 0,
    );
  }
}
