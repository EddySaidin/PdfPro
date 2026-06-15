import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:pdf_pro/core/app_paths.dart';
import 'package:uuid/uuid.dart';

class SavedSignature {
  SavedSignature({
    required this.id,
    required this.name,
    required this.imagePath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String name;
  final String imagePath;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SavedSignature.fromJson(Map<String, dynamic> json) => SavedSignature(
        id: json['id'] as String,
        name: json['name'] as String,
        imagePath: json['imagePath'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class SignatureService {
  final _uuid = const Uuid();
  List<SavedSignature> _signatures = [];

  List<SavedSignature> get signatures => List.unmodifiable(_signatures);

  Future<void> load() async {
    final indexFile =
        File(p.join(await AppPaths.signaturesDir, 'signatures_index.json'));
    if (!await indexFile.exists()) {
      _signatures = [];
      return;
    }
    final list = jsonDecode(await indexFile.readAsString()) as List;
    _signatures = list
        .map((j) => SavedSignature.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  Future<SavedSignature> saveSignature({
    required String name,
    required Uint8List pngBytes,
  }) async {
    final id = _uuid.v4();
    final imagePath = p.join(await AppPaths.signaturesDir, '$id.png');
    await File(imagePath).writeAsBytes(pngBytes);

    final sig = SavedSignature(id: id, name: name, imagePath: imagePath);
    _signatures.add(sig);
    await _saveIndex();
    return sig;
  }

  Future<void> deleteSignature(String id) async {
    final sig = _signatures.firstWhere((s) => s.id == id);
    final file = File(sig.imagePath);
    if (await file.exists()) await file.delete();
    _signatures.removeWhere((s) => s.id == id);
    await _saveIndex();
  }

  Future<void> _saveIndex() async {
    final indexFile =
        File(p.join(await AppPaths.signaturesDir, 'signatures_index.json'));
    await indexFile.writeAsString(
      jsonEncode(_signatures.map((s) => s.toJson()).toList()),
    );
  }
}
