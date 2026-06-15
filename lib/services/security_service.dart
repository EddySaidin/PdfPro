import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:pdf_pro/core/app_paths.dart';

class SecurityService {
  Future<String> _qpdfPath() async {
    final dir = await AppPaths.qpdfDir;
    final target = p.join(dir, 'qpdf.exe');
    if (await File(target).exists()) return target;

    try {
      final data = await rootBundle.load('assets/qpdf/qpdf.exe');
      await File(target).writeAsBytes(data.buffer.asUint8List());
      return target;
    } catch (_) {
      throw Exception(
        'qpdf.exe not found. Place qpdf.exe in assets/qpdf/ for security features.',
      );
    }
  }

  Future<bool> isQpdfAvailable() async {
    try {
      await _qpdfPath();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List> encrypt({
    required Uint8List pdfBytes,
    required String inputPath,
    required String outputPath,
    String? userPassword,
    String? ownerPassword,
    bool restrictPrint = false,
    bool restrictCopy = false,
    bool restrictEdit = false,
  }) async {
    final tempIn = p.join(await AppPaths.qpdfDir, 'temp_in.pdf');
    final tempOut = p.join(await AppPaths.qpdfDir, 'temp_out.pdf');
    await File(tempIn).writeAsBytes(pdfBytes);

    final qpdf = await _qpdfPath();
    final user = userPassword ?? '';
    final owner = ownerPassword ?? userPassword ?? '';

    final args = <String>[
      '--encrypt',
      user,
      owner,
      '256',
    ];

    if (restrictPrint) args.add('--print=none');
    if (restrictCopy) args.add('--extract=n');
    if (restrictEdit) args.add('--modify=none');

    args.addAll(['--', tempIn, tempOut]);

    final result = await Process.run(qpdf, args);
    if (result.exitCode != 0) {
      throw Exception('Encryption failed: ${result.stderr}');
    }

    final bytes = await File(tempOut).readAsBytes();
    await File(outputPath).writeAsBytes(bytes);
    return bytes;
  }

  Future<Uint8List> decrypt({
    required Uint8List pdfBytes,
    required String password,
    required String outputPath,
  }) async {
    final tempIn = p.join(await AppPaths.qpdfDir, 'temp_decrypt_in.pdf');
    final tempOut = p.join(await AppPaths.qpdfDir, 'temp_decrypt_out.pdf');
    await File(tempIn).writeAsBytes(pdfBytes);

    final qpdf = await _qpdfPath();
    final result = await Process.run(qpdf, [
      '--password=$password',
      '--decrypt',
      tempIn,
      tempOut,
    ]);

    if (result.exitCode != 0) {
      throw Exception('Decryption failed. Check the password.');
    }

    final bytes = await File(tempOut).readAsBytes();
    await File(outputPath).writeAsBytes(bytes);
    return bytes;
  }
}
