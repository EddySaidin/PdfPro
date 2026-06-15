import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/core/theme/app_theme.dart';
import 'package:pdf_pro/features/editor/shell/editor_screen.dart';
import 'package:pdf_pro/features/home/home_screen.dart';
import 'package:pdf_pro/features/settings/settings_screen.dart';

class PdfProApp extends ConsumerStatefulWidget {
  const PdfProApp({
    super.key,
    this.initialThemeMode = ThemeMode.system,
    this.initialAnnotationColor = 0xFFFFFF00,
  });

  final ThemeMode initialThemeMode;
  final int initialAnnotationColor;

  @override
  ConsumerState<PdfProApp> createState() => _PdfProAppState();
}

class _PdfProAppState extends ConsumerState<PdfProApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(themeModeProvider.notifier).state = widget.initialThemeMode;
      ref.read(activeColorProvider.notifier).state =
          widget.initialAnnotationColor;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routes: {
        '/': (context) => const HomeScreen(),
        '/editor': (context) => const EditorScreen(),
        '/settings': (context) => const SettingsScreen(),
      },
      initialRoute: '/',
    );
  }
}
