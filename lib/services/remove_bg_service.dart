import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:pdf_pro/core/app_paths.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/models/stamp.dart';
import 'package:pdf_pro/services/settings_service.dart';
import 'package:uuid/uuid.dart';

class RemoveBgException implements Exception {
  RemoveBgException(this.message);
  final String message;

  @override
  String toString() => message;
}

class RemoveBgService {
  Future<Uint8List> removeBackground({
    required Uint8List imageBytes,
    required String? apiKey,
    String filename = 'image.png',
  }) async {
    if (apiKey == null || apiKey.isEmpty) {
      throw RemoveBgException(
        'No remove.bg API key configured. Add your key in Settings, '
        'or upload a pre-transparent PNG manually.',
      );
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse(AppConstants.removeBgApiUrl),
    );
    request.headers['X-Api-Key'] = apiKey;
    request.files.add(
      http.MultipartFile.fromBytes(
        'image_file',
        imageBytes,
        filename: filename,
      ),
    );
    request.fields['size'] = 'auto';

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 200) {
      return response.bodyBytes;
    }

    String message = 'Background removal failed (${response.statusCode})';
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['errors'] != null) {
        message = (body['errors'] as List).join(', ');
      }
    } catch (_) {}

    throw RemoveBgException(message);
  }
}

class StampService {
  StampService(this._settings);

  final SettingsService _settings;
  final _uuid = const Uuid();

  List<StampDefinition> _customStamps = [];

  List<StampDefinition> get allStamps => [...builtInStamps, ..._customStamps];

  List<StampDefinition> stampsForCategory(StampCategory category) =>
      allStamps.where((s) => s.category == category).toList();

  StampDefinition? findById(String id) {
    for (final stamp in allStamps) {
      if (stamp.id == id) return stamp;
    }
    return null;
  }

  Future<void> loadCustomStamps() async {
    final indexFile = File(p.join(await AppPaths.stampsDir, 'stamps_index.json'));
    if (!await indexFile.exists()) {
      _customStamps = [];
      return;
    }
    final list = jsonDecode(await indexFile.readAsString()) as List;
    _customStamps = list
        .map((j) => StampDefinition.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<StampDefinition> saveCustomStamp({
    required String name,
    required String categoryName,
    required Uint8List pngBytes,
  }) async {
    final id = _uuid.v4();
    final categoryDir = Directory(
      p.join(await AppPaths.stampsDir, categoryName),
    );
    if (!await categoryDir.exists()) await categoryDir.create(recursive: true);

    final imagePath = p.join(categoryDir.path, '$id.png');
    await File(imagePath).writeAsBytes(pngBytes);

    final stamp = StampDefinition(
      id: id,
      label: name,
      category: StampCategory.custom,
      imagePath: imagePath,
      isCustom: true,
    );

    _customStamps.add(stamp);
    await _saveIndex();
    return stamp;
  }

  Future<void> deleteCustomStamp(String id) async {
    final stamp = _customStamps.firstWhere((s) => s.id == id);
    if (stamp.imagePath != null) {
      final file = File(stamp.imagePath!);
      if (await file.exists()) await file.delete();
    }
    _customStamps.removeWhere((s) => s.id == id);
    await _saveIndex();
  }

  Future<void> _saveIndex() async {
    final indexFile = File(p.join(await AppPaths.stampsDir, 'stamps_index.json'));
    await indexFile.writeAsString(
      jsonEncode(_customStamps.map((s) => s.toJson()).toList()),
    );
  }

  Future<String> resolveTemplate(String? template) async {
    if (template == null) return '';
    final userName = await _settings.userName;
    final now = DateTime.now();
    return template
        .replaceAll('{userName}', userName)
        .replaceAll('{date}', DateFormat.yMMMd().format(now))
        .replaceAll('{time}', DateFormat.jm().format(now));
  }
}
