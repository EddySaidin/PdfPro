import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/app.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/debug_log.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/services/backend_process_service.dart';
import 'package:pdf_pro/services/settings_service.dart';
import 'package:window_manager/window_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  final settings = SettingsService();
  await settings.init();
  final bounds = await settings.getWindowBounds();

  final windowOptions = WindowOptions(
    size: Size(
      bounds?.w ?? AppConstants.minWindowWidth,
      bounds?.h ?? AppConstants.minWindowHeight,
    ),
    center: bounds == null,
    title: AppConstants.appName,
    minimumSize: const Size(
      AppConstants.minWindowWidth,
      AppConstants.minWindowHeight,
    ),
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    if (bounds != null) {
      await windowManager.setPosition(Offset(bounds.x, bounds.y));
    }
    await windowManager.show();
    await windowManager.focus();
  });

  final themePref = await settings.themePreference;
  final themeMode = settings.themeModeFromPreference(themePref);
  final annotationColor = await settings.defaultAnnotationColor;

  final backendProcess = BackendProcessService();
  final backendReady = await backendProcess.ensureRunning();
  if (!backendReady) {
    DebugLog.warn('App', 'Python OCR backend unavailable — install backend deps');
  }

  DebugLog.feature('App', 'starting', data: {
    'debugLogs': DebugLog.enabled,
    'theme': themeMode.name,
    'backendReady': backendReady,
  });

  runApp(
    ProviderScope(
      overrides: [
        settingsServiceProvider.overrideWithValue(settings),
        backendProcessServiceProvider.overrideWithValue(backendProcess),
        backendReadyProvider.overrideWith((ref) => backendReady),
      ],
      child: PdfProApp(
        initialThemeMode: themeMode,
        initialAnnotationColor: annotationColor,
      ),
    ),
  );
}
