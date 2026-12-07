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

  List<LabResult> parse(String text) {
    final found = <String, LabResult>{};
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      final line = raw.toLowerCase().replaceAll('\t', ' ').trim();
      if (line.isEmpty || line.contains('ratio')) continue;

      final hit = _bestAlias(line);
      if (hit == null || found.containsKey(hit.analyte.key)) continue;

      final rest = line.substring(hit.end).replaceAll(RegExp(r'\([^)]*\)'), ' ');
      final numMatch = _number.firstMatch(rest);
      if (numMatch == null) continue;
      final valueStr = numMatch.group(1)!;
      var value = _toDouble(valueStr);
      if (value == null) continue;

      final (lowStr, highStr) = _printedRange(rest.substring(numMatch.end));
      var low = lowStr == null ? null : _toDouble(lowStr);
      var high = highStr == null ? null : _toDouble(highStr);

      final factor = _unitFactor(hit.analyte.key, value, line);

      // OCR often loses small decimal points ("0.6 - 1.3" -> "06 - 13",
      // "2.4" -> "24"). Repair them using the test's known scale, but only
      // in the reference table's own units so conversions can't confuse it.
      var corrected = false;
      if (factor == 1) {
        final a = hit.analyte;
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
      found[hit.analyte.key] = LabResult(
        key: hit.analyte.key,
        name: hit.analyte.name,
        value: _round(value),
        unit: hit.analyte.unit,
        low: fromReport ? _roundN(low) : hit.analyte.low,
        high: fromReport ? _roundN(high) : hit.analyte.high,
        rangeFromReport: fromReport,
        decimalCorrected: corrected,
        sourceLine: raw.trim(),
      );
    }
    // Keep the order of the reference table so reports look consistent.
    final order = {for (var i = 0; i < analytes.length; i++) analytes[i].key: i};
    return found.values.toList()..sort((a, b) => order[a.key]!.compareTo(order[b.key]!));
  }

  _Hit? _bestAlias(String line) {
    _Hit? best;
    for (final a in _aliases) {
      final m = a.pattern.firstMatch(line);
      if (m == null) continue;
      final len = m.end - m.start;
      if (best == null || len > best.length || (len == best.length && m.start < best.start)) {
        best = _Hit(a.analyte, m.start, m.end);
      }
    }
    return best;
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
      case 'hemoglobin':
        return (line.contains('g/l') && !line.contains('g/dl')) || value > 30 ? 0.1 : 1;
      case 'platelets' || 'wbc':
        return value >= 1000 ? 0.001 : 1; // cells/cumm -> 10^3/uL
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
  final Analyte analyte;
  final int start;
  final int end;
  _Hit(this.analyte, this.start, this.end);
  int get length => end - start;
}
