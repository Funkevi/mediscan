import 'dart:math';

import '../models/models.dart';

/// Turns OCR text from a lab report into structured [LabResult]s.
///
/// Pure Dart with no I/O, so it runs offline on every platform and is
/// easy to unit-test. Works line by line:
///   1. find the longest known test name (alias) on the line,
///   2. take the first number after it as the value,
///   3. if the report prints its own range ("13.0 - 17.0", "< 200"), use it,
///   4. convert common alternative units (mmol/L, g/L, cells/cumm, ...).
class ReportParser {
  final List<Analyte> analytes;
  late final List<_Alias> _aliases;

  ReportParser(this.analytes) {
    _aliases = [
      for (final a in analytes)
        for (final alias in a.aliases)
          _Alias(a, RegExp('(?<![a-z0-9])${RegExp.escape(alias.toLowerCase())}(?![a-z0-9])')),
    ]..sort((x, y) => y.pattern.pattern.length.compareTo(x.pattern.pattern.length));
  }

  // 1,50,000 or 150,000 (thousands separators) | 13.5 | 13,5 | 13
  static final _number = RegExp(r'(?<![a-z0-9.^])(\d{1,3}(?:,\d{2,3})+(?!\d)|\d+(?:[.,]\d+)?)');
  static final _range = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:-|–|—|to)\s*(\d+(?:[.,]\d+)?)');
  static final _lessThan = RegExp(r'(?:<|less than|upto|up to)\s*=?\s*(\d+(?:[.,]\d+)?)');
  static final _moreThan = RegExp(r'(?:>|more than|greater than)\s*=?\s*(\d+(?:[.,]\d+)?)');

  /// Names that look like a known test but are a different measurement.
  /// They are matched like aliases so they claim their part of the line.
  static final _blockers = [
    RegExp(r'(?<![a-z0-9])non[- ]?hdl(?: cholesterol)?'),
    RegExp(r'(?<![a-z0-9])abs(?:olute|\.)? ?(?:neutrophils?|lymphocytes?|monocytes?|eosinophils?|basophils?)(?: count)?'),
    RegExp(r'(?<![a-z0-9])band (?:neutrophils?|forms?|cells?)'),
    RegExp(r'(?<![a-z0-9])(?:unsaturated iron binding capacity|uibc|transferrin saturation)'),
    RegExp(r'(?<![a-z0-9])(?:estimated average glucose|eag|mean (?:blood|plasma) glucose)(?![a-z])'),
    RegExp(r'(?<![a-z0-9])(?:urin(?:e|ary)|24 ?h(?:ou)?r?s?\.?) ?(?:creatinine|albumin|protein|glucose|sodium|potassium|calcium|uric acid|urea)'),
    RegExp(r'(?<![a-z0-9])(?:creatinine|albumin|protein|glucose),? ?urine'),
    RegExp(r'(?<![a-z0-9])micro ?albumin'),
  ];

  /// Words allowed between a test name and its value ("Glucose - Fasting 81",
  /// "T3, Total 1.2"). More than this is a sentence, not a table row.
  static const _maxGapWords = 2;

  /// Lines with more words than this are explanations, not results.
  static const _maxLineWords = 22;

  List<LabResult> parse(String text) {
    final found = <String, LabResult>{};
    for (final raw in _joinWrappedRows(text.split(RegExp(r'\r?\n')))) {
      final line = raw.toLowerCase().replaceAll('\t', ' ').trim();
      if (line.isEmpty || line.contains('ratio')) continue;
      if (RegExp(r'[a-z]{2,}').allMatches(line).length > _maxLineWords) continue;

      // Two-column reports put two tests on one line ("Platelets 250 Basophils 1%"),
      // so each test reads only up to the next test name.
      final hits = _hits(line);
      // In a results table the first test name starts the row. Prose
      // ("first hydroxylation converts vitamin D into 25-OH ...") does not.
      if (hits.isEmpty || RegExp(r'[a-z]{2,}').allMatches(line.substring(0, hits.first.start)).length > 3) continue;
      // A full stop between words means running text ("... vitamin D. Therefore ...").
      if (RegExp(r'(?:^|\s)[a-z]+\. [a-z]{3,}').hasMatch(line)) continue;
      for (var i = 0; i < hits.length; i++) {
        final hit = hits[i];
        if (hit.analyte == null || found.containsKey(hit.analyte!.key)) continue;
        final segEnd = i + 1 < hits.length ? hits[i + 1].start : line.length;
        final result = _read(hit, line.substring(hit.end, segEnd), raw);
        if (result != null) found[result.key] = result;
      }
    }
    // Keep the order of the reference table so reports look consistent.
    final order = {for (var i = 0; i < analytes.length; i++) analytes[i].key: i};
    return found.values.toList()..sort((a, b) => order[a.key]!.compareTo(order[b.key]!));
  }

  /// PDFs and scans often put a long test name on one line and its result
  /// on the next ("Vitamin D (25-OH)" / "24.7 ng/ml 30 - 100"). Join a line
  /// that names a test but has no number with a following line that starts
  /// with one.
  List<String> _joinWrappedRows(List<String> lines) {
    final out = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lower = line.toLowerCase();
      if (!RegExp(r'\d').hasMatch(lower.replaceAll(RegExp(r'\([^)]*\)'), '')) &&
          _hits(lower).any((h) => h.analyte != null)) {
        var j = i + 1;
        while (j < lines.length && j <= i + 2 && lines[j].trim().isEmpty) {
          j++;
        }
        if (j < lines.length && RegExp(r'^\s*[<>]?\s*\d').hasMatch(lines[j])) {
          out.add('${line.trim()} ${lines[j].trim()}');
          i = j;
          continue;
        }
      }
      out.add(line);
    }
    return out;
  }

  LabResult? _read(_Hit hit, String segment, String raw) {
    final a = hit.analyte!;
    final rest = segment.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    final numMatch = _number.firstMatch(rest);
    if (numMatch == null) return null;
    if (RegExp(r'[a-z]{2,}').allMatches(rest.substring(0, numMatch.start)).length > _maxGapWords) return null;
    final valueStr = numMatch.group(1)!;
    var value = _toDouble(valueStr);
    if (value == null) return null;

    // Tiered ranges ("Deficiency: < 20, Insufficiency: 20-29, Sufficiency:
    // 30-100") list cut-offs for problems, not the normal range, and only
    // the first tier fits on the line. Use the built-in range instead.
    final after = rest.substring(numMatch.end);
    final tiered = RegExp(r'deficien|insufficien|toxic|pre-?diabet|diabet|borderline|high risk').hasMatch(after);
    final (lowStr, highStr) = tiered ? (null, null) : _printedRange(after);
    var low = lowStr == null ? null : _toDouble(lowStr);
    var high = highStr == null ? null : _toDouble(highStr);

    final factor = _unitFactor(a.key, value, segment);

    // OCR often loses small decimal points ("0.6 - 1.3" -> "06 - 13",
    // "2.4" -> "24"). Repair them using the test's known scale, but only
    // in the reference table's own units so conversions can't confuse it.
    var corrected = false;
    if (factor == 1) {
      final fixedLow = _restoreBound(lowStr, low, a.low ?? a.high);
      final fixedHigh = _restoreBound(highStr, high, a.high ?? a.low);
      final rangeWasLossy = fixedLow != low || fixedHigh != high;
      low = fixedLow;
      high = fixedHigh;
      final fixedValue = _restoreValue(
          valueStr, value, _geoMid(low, high) ?? _geoMid(a.low, a.high), rangeWasLossy);
      corrected = rangeWasLossy || fixedValue != value;
      value = fixedValue;
    }

    value *= factor;
    if (low != null) low *= factor;
    if (high != null) high *= factor;

    final fromReport = _plausible(value, low, high);
    return LabResult(
      key: a.key,
      name: a.name,
      value: _round(value),
      unit: a.unit,
      low: fromReport ? _roundN(low) : a.low,
      high: fromReport ? _roundN(high) : a.high,
      rangeFromReport: fromReport,
      decimalCorrected: corrected,
      sourceLine: raw.trim(),
    );
  }

  /// Every test name (and blocker) on the line, left to right, without
  /// overlaps. At each position the longest name wins, so "mchc" beats
  /// "mch" and "glycated haemoglobin" beats "haemoglobin".
  List<_Hit> _hits(String line) {
    final all = <_Hit>[
      for (final a in _aliases)
        for (final m in a.pattern.allMatches(line)) _Hit(a.analyte, m.start, m.end),
      for (final b in _blockers)
        for (final m in b.allMatches(line)) _Hit(null, m.start, m.end),
    ]..sort((x, y) => x.start != y.start ? x.start.compareTo(y.start) : y.length.compareTo(x.length));
    final out = <_Hit>[];
    for (final h in all) {
      if (out.isNotEmpty && h.start < out.last.end) {
        // Overlap: keep whichever is longer.
        if (h.length > out.last.length) out[out.length - 1] = h;
        continue;
      }
      out.add(h);
    }
    return out;
  }

  /// The printed range as the raw number strings, so decimal repair can
  /// see whether a decimal point was present.
  (String?, String?) _printedRange(String s) {
    final r = _range.firstMatch(s);
    if (r != null) return (r.group(1)!, r.group(2)!);
    final lt = _lessThan.firstMatch(s);
    if (lt != null) return (null, lt.group(1)!);
    final gt = _moreThan.firstMatch(s);
    if (gt != null) return (gt.group(1)!, null);
    return (null, null);
  }

  static final _ln4 = log(4), _ln3 = log(3), _ln2_5 = log(2.5);

  static bool _hasDecimal(String s) => s.contains('.') || RegExp(r'^\d+,\d{1,2}$').hasMatch(s);

  /// "06" can only be "0.6".
  static double? _leadingZero(String s) =>
      s.length >= 2 && s.startsWith('0') && !_hasDecimal(s) ? double.tryParse('0.${s.substring(1)}') : null;

  /// Fix a range bound that lost its decimal point, e.g. HbA1c "56" -> 5.6
  /// when the test's usual bound is 5.6.
  static double? _restoreBound(String? s, double? v, double? expected) {
    if (s == null || v == null || _hasDecimal(s)) return v;
    final lz = _leadingZero(s);
    if (lz != null) return lz;
    if (expected == null || expected <= 0 || v <= 0) return v;
    if ((log(v / expected)).abs() < _ln4) return v;
    for (final f in const [0.1, 0.01]) {
      if ((log(v * f / expected)).abs() < _ln2_5) return _round(v * f);
    }
    return v;
  }

  /// Fix a value that lost its decimal point. Without a leading zero this is
  /// only attempted when the range on the same line also lost decimals, and
  /// only when the repaired value fits that range far better.
  static double _restoreValue(String s, double v, double? ref, bool lineLostDecimals) {
    if (_hasDecimal(s)) return v;
    final lz = _leadingZero(s);
    if (lz != null) return lz;
    if (!lineLostDecimals || ref == null || ref <= 0 || v <= 0) return v;
    final d0 = (log(v / ref)).abs();
    if (d0 < _ln4) return v;
    var best = v, bestD = d0;
    for (final f in const [0.1, 0.01]) {
      final d = (log(v * f / ref)).abs();
      if (d < bestD) {
        best = _round(v * f);
        bestD = d;
      }
    }
    return bestD < d0 - _ln3 ? best : v;
  }

  static double? _geoMid(double? lo, double? hi) {
    if (lo != null && hi != null && lo > 0 && hi > 0) return sqrt(lo * hi);
    return hi ?? lo;
  }

  /// Converts alternative units to the unit in the reference table.
  double _unitFactor(String key, double value, String line) {
    final mmol = line.contains('mmol');
    final umol = line.contains('umol') || line.contains('µmol') || line.contains('μmol');
    switch (key) {
      case 'glucose_fasting':
        return mmol ? 18.0 : 1;
      case 'cholesterol_total' || 'ldl' || 'hdl':
        return mmol ? 38.67 : 1;
      case 'triglycerides':
        return mmol ? 88.57 : 1;
      case 'creatinine':
        return umol ? 1 / 88.4 : 1;
      case 'glucose_pp' || 'glucose_random':
        return mmol ? 18.0 : 1;
      case 'vldl':
        return mmol ? 38.67 : 1;
      case 'hemoglobin':
        return (line.contains('g/l') && !line.contains('g/dl')) || value > 30 ? 0.1 : 1;
      case 'mchc':
        return value > 100 ? 0.1 : 1; // g/L -> g/dL
      case 'hematocrit':
        return value < 1.5 ? 100 : 1; // L/L fraction -> %
      case 'wbc':
        return value >= 1000 ? 0.001 : 1; // cells/cumm -> 10^3/uL
      case 'platelets':
        if (line.contains('lakh')) return 100; // 1.5 lakh/cumm -> 150 x10^3/uL
        // Platelets in cells/uL are always in the thousands; "1070 x10^9/L"
        // is already in 10^3/uL.
        return value >= 5000 ? 0.001 : 1;
      case 'bilirubin_total' || 'bilirubin_direct':
        return umol ? 1 / 17.1 : 1;
      case 'albumin' || 'total_protein':
        return (line.contains('g/l') && !line.contains('g/dl')) || value > 20 ? 0.1 : 1;
      case 'calcium':
        return mmol ? 4.008 : 1;
      case 'magnesium':
        return mmol ? 2.431 : 1;
      case 'phosphorus':
        return mmol ? 3.097 : 1;
      case 'uric_acid':
        return umol ? 1 / 59.48 : 1;
      case 'urea_serum':
        return mmol ? 6.006 : 1;
      case 'urea':
        return mmol ? 2.801 : 1; // BUN
      case 'iron' || 'tibc':
        return umol ? 5.585 : 1;
      case 'vitamin_d':
        return line.contains('nmol') ? 0.4 : 1;
      case 'vitamin_b12':
        return line.contains('pmol') ? 1.355 : 1;
      case 'free_t4':
        return line.contains('pmol') ? 0.0777 : 1;
      case 'free_t3':
        return line.contains('pmol') ? 0.651 : 1;
      case 'crp':
        return line.contains('mg/dl') ? 10 : 1;
      case 'hba1c':
        // IFCC mmol/mol -> NGSP %
        return line.contains('mmol/mol') ? (0.0915 + 2.15 / value) : 1;
      default:
        return 1;
    }
  }

  /// Only trust a printed range if it is sane and in the same ballpark as the value.
  bool _plausible(double value, double? low, double? high) {
    if (low == null && high == null) return false;
    if (low != null && high != null && low >= high) return false;
    final ref = high ?? low!;
    if (ref <= 0) return false;
    final ratio = value / ref;
    return ratio > 0.05 && ratio < 20;
  }

  static double? _toDouble(String s) {
    if (RegExp(r'^\d{1,3}(,\d{2,3})+$').hasMatch(s)) s = s.replaceAll(',', '');
    return double.tryParse(s.replaceAll(',', '.'));
  }

  static double _round(double v) => (v * 100).roundToDouble() / 100;
  static double? _roundN(double? v) => v == null ? null : _round(v);
}

class _Alias {
  final Analyte analyte;
  final RegExp pattern;
  _Alias(this.analyte, this.pattern);
}

class _Hit {
  final Analyte? analyte; // null for a blocker
  final int start;
  final int end;
  _Hit(this.analyte, this.start, this.end);
  int get length => end - start;
}
