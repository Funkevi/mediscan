import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/models.dart';

/// Talks to the optional FastAPI backend (history sync, trends, LLM summary, server OCR).
/// The app works fully without it.
class ApiClient {
  String baseUrl;
  final String deviceId;
  final http.Client _http;

  ApiClient({required this.baseUrl, required this.deviceId, http.Client? client})
      : _http = client ?? http.Client();

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Uri _u(String path) => Uri.parse('${baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}$path');

  Map<String, String> get _headers => {'Content-Type': 'application/json', 'X-Device-Id': deviceId};

  Future<bool> health() async {
    try {
      final r = await _http.get(_u('/health')).timeout(const Duration(seconds: 4));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<String> ocr(Uint8List bytes, String filename) async {
    final req = http.MultipartRequest('POST', _u('/ocr'))
      ..headers['X-Device-Id'] = deviceId
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 60)));
    _check(res);
    return (jsonDecode(res.body) as Map<String, dynamic>)['text'] as String;
  }

  /// Chest X-ray screening (needs the server's optional X-ray model).
  Future<XrayResult> xray(Uint8List bytes, String filename) async {
    final req = http.MultipartRequest('POST', _u('/xray'))
      ..headers['X-Device-Id'] = deviceId
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 120)));
    if (res.statusCode == 422 || res.statusCode == 503 || res.statusCode == 400 || res.statusCode == 413) {
      String detail = res.body;
      try {
        detail = (jsonDecode(res.body) as Map)['detail'] as String;
      } catch (_) {}
      throw XrayRejected(res.statusCode, detail);
    }
    _check(res);
    return XrayResult.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Returns (summary, source) where source is 'llm' or 'rules'.
  Future<(String, String)> summarize(List<LabResult> results) async {
    final res = await _http
        .post(_u('/summarize'),
            headers: _headers, body: jsonEncode({'results': results.map((r) => r.toJson()).toList()}))
        .timeout(const Duration(seconds: 90));
    _check(res);
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    return (j['summary'] as String, j['source'] as String);
  }

  Future<void> uploadReport(Report r) async {
    final res = await _http
        .put(_u('/reports/${Uri.encodeComponent(r.id)}'), headers: _headers, body: jsonEncode(r.toJson()))
        .timeout(const Duration(seconds: 15));
    _check(res);
  }

  Future<void> deleteReport(String id) async {
    final res = await _http
        .delete(_u('/reports/${Uri.encodeComponent(id)}'), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 404) _check(res);
  }

  Future<List<Report>> fetchReports() async {
    final res = await _http.get(_u('/reports'), headers: _headers).timeout(const Duration(seconds: 15));
    _check(res);
    return (jsonDecode(res.body) as List)
        .map((e) => Report.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  void _check(http.Response r) {
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw ApiException(r.statusCode, r.body);
    }
  }
}

class ApiException implements Exception {
  final int status;
  final String body;
  ApiException(this.status, this.body);
  @override
  String toString() => 'Server error $status: $body';
}

/// The server refused the image (not an X-ray, too big, model not installed).
class XrayRejected implements Exception {
  final int status;
  final String message;
  XrayRejected(this.status, this.message);
  @override
  String toString() => message;
}

class XrayFinding {
  final String key, name, level, about;
  final double probability;
  const XrayFinding({required this.key, required this.name, required this.level, required this.about, required this.probability});
  factory XrayFinding.fromJson(Map<String, dynamic> j) => XrayFinding(
        key: j['key'] as String,
        name: j['name'] as String,
        level: j['level'] as String,
        about: j['about'] as String,
        probability: (j['probability'] as num).toDouble(),
      );
}

class XrayResult {
  final String model;
  final String disclaimer;
  final List<XrayFinding> findings;
  const XrayResult({required this.model, required this.disclaimer, required this.findings});
  factory XrayResult.fromJson(Map<String, dynamic> j) => XrayResult(
        model: j['model'] as String,
        disclaimer: j['disclaimer'] as String,
        findings: [for (final f in j['findings'] as List) XrayFinding.fromJson(f as Map<String, dynamic>)],
      );
}
