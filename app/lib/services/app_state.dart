import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'api_client.dart';
import 'document_reader.dart';
import 'explainer.dart';
import 'medicine_service.dart';
import 'ocr/ocr_service.dart';
import 'reference_db.dart';
import 'report_parser.dart';

/// App-wide state: settings, the local report history and shared services.
/// History is stored on the device, so everything works offline; syncing to
/// the backend is optional and best-effort.
class AppState extends ChangeNotifier {
  static const _kReports = 'reports_v1';
  static const _kBackend = 'backend_url';
  static const _kDevice = 'device_id';
  static const _kSync = 'sync_enabled';
  static const _kTheme = 'theme_mode';

  final SharedPreferences _prefs;
  final ReferenceDb refs;
  final ReportParser parser;
  final Explainer explainer;
  final ApiClient api;
  late final OcrService ocr = OcrService(api: api);
  late final DocumentReader reader = DocumentReader(ocr);
  final MedicineService medicines;

  List<Report> _reports = [];
  bool syncEnabled;
  ThemeMode themeMode = ThemeMode.system;
  String? lastSyncError;

  AppState._(this._prefs, this.refs, this.api, this.syncEnabled, this.medicines)
      : parser = ReportParser(refs.analytes),
        explainer = Explainer(refs.analytes);

  static Future<AppState> create({ReferenceDb? refs, MedicineService? medicines}) async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString(_kDevice);
    if (deviceId == null) {
      final rnd = Random.secure();
      deviceId = List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString(_kDevice, deviceId);
    }
    final state = AppState._(
      prefs,
      refs ?? await ReferenceDb.load(),
      ApiClient(baseUrl: prefs.getString(_kBackend) ?? '', deviceId: deviceId),
      prefs.getBool(_kSync) ?? false,
      medicines ?? MedicineService(),
    );
    state.themeMode = ThemeMode.values.asNameMap()[prefs.getString(_kTheme)] ?? ThemeMode.system;
    state._loadReports();
    return state;
  }

  List<Report> get reports => List.unmodifiable(_reports);

  void _loadReports() {
    final raw = _prefs.getString(_kReports);
    if (raw == null) return;
    try {
      _reports = (jsonDecode(raw) as List)
          .map((e) => Report.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.takenAt.compareTo(a.takenAt));
    } catch (_) {
      _reports = [];
    }
  }

  Future<void> _persist() async {
    _reports.sort((a, b) => b.takenAt.compareTo(a.takenAt));
    await _prefs.setString(_kReports, jsonEncode(_reports.map((r) => r.toJson()).toList()));
    notifyListeners();
  }

  Future<void> saveReport(Report r) async {
    _reports.removeWhere((x) => x.id == r.id);
    _reports.add(r);
    await _persist();
    await _sync(() => api.uploadReport(r));
  }

  Future<void> deleteReport(String id) async {
    _reports.removeWhere((x) => x.id == id);
    await _persist();
    await _sync(() => api.deleteReport(id));
  }

  Future<void> _sync(Future<void> Function() op) async {
    if (!syncEnabled || !api.isConfigured) return;
    try {
      await op();
      lastSyncError = null;
    } catch (e) {
      lastSyncError = e.toString();
    }
    notifyListeners();
  }

  /// Two-way sync: uploads every local report, then downloads any the
  /// server has that this device does not. Returns (uploaded, downloaded).
  Future<(int, int)> syncNow() async {
    for (final r in List.of(_reports)) {
      await api.uploadReport(r);
    }
    final remote = await api.fetchReports();
    final have = {for (final r in _reports) r.id};
    final fresh = remote.where((r) => !have.contains(r.id)).toList();
    _reports.addAll(fresh);
    lastSyncError = null;
    await _persist();
    return (have.length, fresh.length);
  }

  Future<void> setBackendUrl(String url) async {
    api.baseUrl = url.trim();
    await _prefs.setString(_kBackend, api.baseUrl);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    notifyListeners();
    await _prefs.setString(_kTheme, m.name);
  }

  Future<void> setSyncEnabled(bool v) async {
    syncEnabled = v;
    await _prefs.setBool(_kSync, v);
    notifyListeners();
    if (v) await _sync(syncNow);
  }

  /// Every value of one test across all saved reports, oldest first.
  List<(DateTime, LabResult)> series(String key) {
    final out = <(DateTime, LabResult)>[];
    for (final r in _reports) {
      for (final x in r.results) {
        if (x.key == key) out.add((r.takenAt, x));
      }
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out;
  }

  /// Test keys that appear in at least one saved report.
  List<String> trackedKeys() {
    final keys = <String>{for (final r in _reports) for (final x in r.results) x.key};
    return refs.analytes.map((a) => a.key).where(keys.contains).toList();
  }

  Report newReport(String text) => Report(
        id: '${DateTime.now().microsecondsSinceEpoch}-${api.deviceId.substring(0, 6)}',
        title: 'Lab report',
        takenAt: DateTime.now(),
        results: parser.parse(text),
        rawText: text,
      );
}
