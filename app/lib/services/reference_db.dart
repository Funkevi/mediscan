import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';

/// Loads the bundled reference-range table (assets/reference_ranges.json).
class ReferenceDb {
  final List<Analyte> analytes;
  ReferenceDb(this.analytes);

  static ReferenceDb fromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return ReferenceDb((j['analytes'] as List)
        .map((e) => Analyte.fromJson(e as Map<String, dynamic>))
        .toList());
  }

  static Future<ReferenceDb> load() async =>
      fromJsonString(await rootBundle.loadString('assets/reference_ranges.json'));

  Analyte? byKey(String key) {
    for (final a in analytes) {
      if (a.key == key) return a;
    }
    return null;
  }
}
