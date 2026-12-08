import 'package:flutter/material.dart';

import '../widgets/app_scope.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  TextEditingController? _url;
  String? _status;
  bool _checking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _url ??= TextEditingController(text: AppScope.read(context).api.baseUrl);
  }

  Future<void> _test() async {
    final state = AppScope.read(context);
    await state.setBackendUrl(_url!.text);
    setState(() => _checking = true);
    final ok = await state.api.health();
    setState(() {
      _checking = false;
      _status = ok ? 'Connected' : 'Could not reach the server';
    });
  }

  Future<void> _syncNow() async {
    final state = AppScope.read(context);
    try {
      final (up, down) = await state.syncNow();
      setState(() => _status = 'Uploaded $up, downloaded $down new');
    } catch (e) {
      setState(() => _status = 'Sync failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 120), children: [
        Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const IconBadge(Icons.palette_outlined),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Appearance', style: tt.titleMedium)),
                ]),
                const SizedBox(height: 14),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded), label: Text('System')),
                    ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Dark')),
                  ],
                  selected: {state.themeMode},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => state.setThemeMode(s.first),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const IconBadge(Icons.cloud_outlined),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Server (optional)', style: tt.titleMedium)),
                ]),
                const SizedBox(height: 8),
                Text(
                  'Scanning, flagging and explanations all work offline. A MediScan server adds cloud history, '
                  'AI summaries from a language model and OCR for devices without a local engine.',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _url,
                  decoration: const InputDecoration(
                    labelText: 'Server URL',
                    hintText: 'http://192.168.1.20:8000',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                  onSubmitted: (_) => _test(),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  FilledButton.tonal(
                    onPressed: _checking ? null : _test,
                    child: Text(_checking ? 'Checking...' : 'Save and test'),
                  ),
                  const SizedBox(width: 12),
                  if (_status != null) Expanded(child: Text(_status!)),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const IconBadge(Icons.sync_rounded),
                  title: const Text('Sync saved reports'),
                  subtitle: const Text('Keep a copy on your MediScan server'),
                  value: state.syncEnabled,
                  onChanged: state.api.isConfigured ? state.setSyncEnabled : null,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: state.api.isConfigured ? _syncNow : null,
                    icon: const Icon(Icons.sync),
                    label: const Text('Sync now'),
                  ),
                ),
                if (state.lastSyncError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Last sync error: ${state.lastSyncError}', style: TextStyle(color: cs.error)),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const IconBadge(Icons.info_outline_rounded),
                  const SizedBox(width: 12),
                  Text('About', style: tt.titleMedium),
                ]),
                const SizedBox(height: 12),
                Text('Reading engine on this device: ${state.ocr.localEngineName}'),
                const SizedBox(height: 4),
                Text('Tests recognised: ${state.refs.analytes.length}', style: tt.bodySmall),
                Text('Device ID: ${state.api.deviceId}', style: tt.bodySmall),
              ]),
            ),
            const SizedBox(height: 16),
            const DisclaimerNote(),
          ]),
        ),
      ]),
    );
  }
}
