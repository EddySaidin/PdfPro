import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf_pro/core/constants.dart';
import 'package:pdf_pro/core/providers.dart';
import 'package:pdf_pro/services/settings_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _userNameController = TextEditingController();
  final _initialsController = TextEditingController();
  final _apiKeyController = TextEditingController();
  double _stampOpacity = 1.0;
  int _annotationColor = 0xFFFFFF00;
  int _autoSaveInterval = 0;
  AppThemePreference _theme = AppThemePreference.system;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = ref.read(settingsServiceProvider);
    _userNameController.text = await settings.userName;
    _initialsController.text = await settings.userInitials;
    final apiKey = await settings.removeBgApiKey;
    _apiKeyController.text = apiKey ?? '';
    _stampOpacity = await settings.defaultStampOpacity;
    _annotationColor = await settings.defaultAnnotationColor;
    _autoSaveInterval = await settings.autoSaveInterval;
    _theme = await settings.themePreference;
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _userNameController.dispose();
    _initialsController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final settings = ref.read(settingsServiceProvider);
    await settings.setUserName(_userNameController.text);
    await settings.setUserInitials(_initialsController.text);
    await settings.setRemoveBgApiKey(
      _apiKeyController.text.isEmpty ? null : _apiKeyController.text,
    );
    await settings.setDefaultStampOpacity(_stampOpacity);
    await settings.setDefaultAnnotationColor(_annotationColor);
    await settings.setAutoSaveInterval(_autoSaveInterval);
    await settings.setThemePreference(_theme);

    ref.read(themeModeProvider.notifier).state =
        settings.themeModeFromPreference(_theme);
    ref.read(activeColorProvider.notifier).state = _annotationColor;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings saved')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings — PDF Pro'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('User Profile', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _userNameController,
            decoration: const InputDecoration(
              labelText: 'User Name',
              border: OutlineInputBorder(),
              helperText: 'Used in dynamic stamps and comments',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _initialsController,
            decoration: const InputDecoration(
              labelText: 'Initials',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          Text('remove.bg API', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _apiKeyController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'API Key',
              border: OutlineInputBorder(),
              helperText:
                  'Stored securely. Required for automatic background removal.',
            ),
          ),
          const SizedBox(height: 24),
          Text('Defaults', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Text('Default Stamp Opacity: ${(_stampOpacity * 100).round()}%'),
          Slider(
            value: _stampOpacity,
            min: 0,
            max: 1,
            onChanged: (v) => setState(() => _stampOpacity = v),
          ),
          Text('Auto-save Interval: $_autoSaveInterval min (0 = off)'),
          Slider(
            value: _autoSaveInterval.toDouble(),
            min: 0,
            max: 30,
            divisions: 30,
            onChanged: (v) => setState(() => _autoSaveInterval = v.round()),
          ),
          const SizedBox(height: 24),
          Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SegmentedButton<AppThemePreference>(
            segments: const [
              ButtonSegment(value: AppThemePreference.light, label: Text('Light')),
              ButtonSegment(value: AppThemePreference.dark, label: Text('Dark')),
              ButtonSegment(value: AppThemePreference.system, label: Text('System')),
            ],
            selected: {_theme},
            onSelectionChanged: (s) => setState(() => _theme = s.first),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: _save,
            child: const Text('Save Settings'),
          ),
          const SizedBox(height: 24),
          const Divider(),
          ListTile(
            title: Text('About ${AppConstants.appName}'),
            subtitle: Text(
              'Version ${AppConstants.appVersion}\n'
              'PDF Pro is a trademark of PDF Pro Software.',
            ),
          ),
        ],
      ),
    );
  }
}
