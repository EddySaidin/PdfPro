import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppPaths {
  static Future<String> get appDataDir async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'PDF Pro'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  static Future<String> get stampsDir async {
    final dir = Directory(p.join(await appDataDir, 'stamps'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  static Future<String> get signaturesDir async {
    final dir = Directory(p.join(await appDataDir, 'signatures'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  static Future<String> get thumbCacheDir async {
    final dir = Directory(p.join(await appDataDir, 'thumb_cache'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  static Future<String> get qpdfDir async {
    final dir = Directory(p.join(await appDataDir, 'qpdf'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir.path;
  }

  static String sidecarPathFor(String pdfPath) => '$pdfPath.pdfpro.json';

  /// Locates the Python backend folder (dev tree or release bundle).
  static String get backendDir {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final sibling = p.join(exeDir, 'backend');
    if (Directory(sibling).existsSync()) return sibling;

    final fromCwd = p.join(Directory.current.path, 'backend');
    if (Directory(fromCwd).existsSync()) return fromCwd;

    var dir = Directory.current;
    for (var i = 0; i < 6; i++) {
      final candidate = p.join(dir.path, 'backend');
      if (Directory(candidate).existsSync()) return candidate;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }

    return fromCwd;
  }
}
