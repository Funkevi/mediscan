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
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Server (optional)', style: tt.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Scanning, flagging and explanations all work offline. A MediScan server adds cloud history, '
              'AI summaries from a language model and OCR for devices without a local engine.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _url,
              decoration: const InputDecoration(
                labelText: 'Server URL',
                hintText: 'http://192.168.1.20:8000',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _test(),
            ),
            const SizedBox(height: 8),
            Row(children: [
              FilledButton.tonal(
                onPressed: _checking ? null : _test,
                child: Text(_checking ? 'Checking...' : 'Save and test'),
              ),
              const SizedBox(width: 12),
              if (_status != null) Expanded(child: Text(_status!)),
            ]),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sync saved reports to the server'),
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
              Text('Last sync error: ${state.lastSyncError}', style: TextStyle(color: cs.error)),
            const Divider(height: 32),
            Text('About', style: tt.titleMedium),
            const SizedBox(height: 8),
            Text('OCR engine on this device: ${state.ocr.localEngineName}'),
            Text('Device ID: ${state.api.deviceId}', style: tt.bodySmall),
            Text('Tests recognised: ${state.refs.analytes.length}', style: tt.bodySmall),
            const SizedBox(height: 12),
            Text(disclaimer, style: tt.bodySmall?.copyWith(color: cs.outline)),
          ]),
        ),
      ]),
    );
  }
}
