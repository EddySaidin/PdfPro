import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pdf_pro/core/app_paths.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/services/python_backend_service.dart';

/// Starts and monitors the local Python FastAPI backend.
class BackendProcessService {
  static const _tag = 'BackendProcess';

  Process? _process;
  final PythonBackendService _client = PythonBackendService();

  bool get isRunning => _process != null;

  Future<bool> ensureRunning() async {
    if (await _client.isHealthy()) {
      DebugLog.feature(_tag, 'backend already healthy');
      return true;
    }

    final backendDir = AppPaths.backendDir;
    final python = _resolvePython(backendDir);
    if (python == null) {
      DebugLog.warn(_tag, 'Python not found for backend');
      return false;
    }

    DebugLog.feature(_tag, 'starting backend', data: {
      'python': python,
      'dir': backendDir,
    });

    _process = await Process.start(
      python,
      [
        '-m',
        'uvicorn',
        'main:app',
        '--host',
        '127.0.0.1',
        '--port',
        '${AppConstants.backendPort}',
      ],
      workingDirectory: backendDir,
      mode: ProcessStartMode.detachedWithStdio,
    );

    _process!.stderr.transform(const SystemEncoding().decoder).listen((line) {
      if (line.trim().isNotEmpty) {
        DebugLog.feature(_tag, 'stderr', data: {'line': line.trim()});
      }
    });

    for (var attempt = 0; attempt < 60; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (await _client.isHealthy()) {
        DebugLog.feature(_tag, 'backend ready', data: {'attempts': attempt + 1});
        return true;
      }
    }

    DebugLog.warn(_tag, 'backend failed to become healthy');
    return false;
  }

  Future<void> dispose() async {
    _process?.kill();
    _process = null;
  }

  String? _resolvePython(String backendDir) {
    if (Platform.isWindows) {
      final venvPython =
          p.join(backendDir, '.venv', 'Scripts', 'python.exe');
      if (File(venvPython).existsSync()) return venvPython;
    } else {
      final venvPython = p.join(backendDir, '.venv', 'bin', 'python3');
      if (File(venvPython).existsSync()) return venvPython;
    }

    for (final candidate in ['python', 'python3', 'py']) {
      try {
        final result = Process.runSync(candidate, ['--version']);
        if (result.exitCode == 0) return candidate;
      } catch (_) {}
    }
    return null;
  }
}
