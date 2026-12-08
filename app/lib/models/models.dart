/// Core data types shared by the parser, storage, UI and API client.
library;

enum ResultStatus { low, normal, high }

ResultStatus statusFromName(String s) =>
    ResultStatus.values.firstWhere((e) => e.name == s, orElse: () => ResultStatus.normal);

/// A lab test we know how to recognise, with a default adult reference range.
class Analyte {
  final String key;
  final String name;
  final String unit;
  final double? low;
  final double? high;
  final List<String> aliases;
  final String about;
  final String lowText;
  final String highText;

  const Analyte({
    required this.key,
    required this.name,
    required this.unit,
    required this.low,
    required this.high,
    required this.aliases,
    this.about = '',
    this.lowText = '',
    this.highText = '',
  });

  factory Analyte.fromJson(Map<String, dynamic> j) => Analyte(
        key: j['key'] as String,
        name: j['name'] as String,
        unit: j['unit'] as String,
        low: (j['low'] as num?)?.toDouble(),
        high: (j['high'] as num?)?.toDouble(),
        aliases: (j['aliases'] as List).cast<String>(),
        about: j['about'] as String? ?? '',
        lowText: j['lowText'] as String? ?? '',
        highText: j['highText'] as String? ?? '',
      );
}

/// One measured value pulled out of a report.
class LabResult {
  final String key;
  final String name;
  final double value;
  final String unit;
  final double? low;
  final double? high;

  /// True when [low]/[high] came from the range printed on the report itself.
  final bool rangeFromReport;

  /// True when the parser restored a decimal point the OCR dropped
  /// (e.g. "24" -> 2.4). The UI asks the user to double-check these.
  final bool decimalCorrected;
  final String sourceLine;

  const LabResult({
    required this.key,
    required this.name,
    required this.value,
    required this.unit,
    required this.low,
    required this.high,
    this.rangeFromReport = false,
    this.decimalCorrected = false,
    this.sourceLine = '',
  });

  ResultStatus get status {
    if (low != null && value < low!) return ResultStatus.low;
    if (high != null && value > high!) return ResultStatus.high;
    return ResultStatus.normal;
  }

  bool get isAbnormal => status != ResultStatus.normal;

  String get rangeLabel {
    String f(double v) => formatNumber(v);
    if (low != null && high != null) return '${f(low!)} - ${f(high!)} $unit';
    if (high != null) return '< ${f(high!)} $unit';
    if (low != null) return '> ${f(low!)} $unit';
    return 'no range';
  }

  LabResult copyWith({double? value, double? low, double? high}) => LabResult(
        key: key,
        name: name,
        value: value ?? this.value,
        unit: unit,
        low: low ?? this.low,
        high: high ?? this.high,
        rangeFromReport: rangeFromReport,
        // A value the user typed in themselves no longer needs checking.
        decimalCorrected: value == null && decimalCorrected,
        sourceLine: sourceLine,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'name': name,
        'value': value,
        'unit': unit,
        'low': low,
        'high': high,
        'status': status.name,
        'range_from_report': rangeFromReport,
        'decimal_corrected': decimalCorrected,
      };

  factory LabResult.fromJson(Map<String, dynamic> j) => LabResult(
        key: j['key'] as String,
        name: j['name'] as String,
        value: (j['value'] as num).toDouble(),
        unit: j['unit'] as String,
        low: (j['low'] as num?)?.toDouble(),
        high: (j['high'] as num?)?.toDouble(),
        rangeFromReport: j['range_from_report'] as bool? ?? false,
        decimalCorrected: j['decimal_corrected'] as bool? ?? false,
      );
}

/// A scanned report: when it was taken and what was found in it.
class Report {
  final String id;
  final String title;
  final DateTime takenAt;
  final List<LabResult> results;
  final String rawText;
  final String? aiSummary;

  const Report({
    required this.id,
    required this.title,
    required this.takenAt,
    required this.results,
    this.rawText = '',
    this.aiSummary,
  });

  int get abnormalCount => results.where((r) => r.isAbnormal).length;

  Report copyWith({String? title, DateTime? takenAt, List<LabResult>? results, String? aiSummary}) =>
      Report(
        id: id,
        title: title ?? this.title,
        takenAt: takenAt ?? this.takenAt,
        results: results ?? this.results,
        rawText: rawText,
        aiSummary: aiSummary ?? this.aiSummary,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'taken_at': takenAt.toIso8601String(),
        'results': results.map((r) => r.toJson()).toList(),
        'raw_text': rawText,
        'ai_summary': aiSummary,
      };

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: j['id'] as String,
        title: j['title'] as String,
        takenAt: DateTime.parse(j['taken_at'] as String),
        results: (j['results'] as List)
            .map((e) => LabResult.fromJson(e as Map<String, dynamic>))
            .toList(),
        rawText: j['raw_text'] as String? ?? '',
        aiSummary: j['ai_summary'] as String?,
      );
}

/// Groups tests by body system for display.
const testCategories = <(String, List<String>)>[
  ('Blood count', ['hemoglobin', 'hematocrit', 'rbc', 'wbc', 'platelets', 'mcv', 'mch', 'mchc', 'rdw', 'mpv', 'esr']),
  ('White cell types', ['neutrophils', 'lymphocytes', 'monocytes', 'eosinophils', 'basophils']),
  ('Blood sugar', ['glucose_fasting', 'glucose_pp', 'glucose_random', 'hba1c']),
  ('Heart & cholesterol', ['cholesterol_total', 'ldl', 'hdl', 'vldl', 'triglycerides']),
  ('Kidney', ['creatinine', 'egfr', 'urea', 'urea_serum', 'uric_acid']),
  ('Liver', ['alt', 'ast', 'alp', 'ggt', 'bilirubin_total', 'bilirubin_direct', 'albumin', 'total_protein']),
  ('Thyroid', ['tsh', 'free_t4', 'free_t3', 't4_total', 't3_total']),
  ('Vitamins & iron', ['vitamin_d', 'vitamin_b12', 'folate', 'ferritin', 'iron', 'tibc']),
  ('Salts & minerals', ['sodium', 'potassium', 'chloride', 'bicarbonate', 'calcium', 'magnesium', 'phosphorus']),
  ('Inflammation', ['crp']),
];

String categoryOf(String key) {
  for (final (name, keys) in testCategories) {
    if (keys.contains(key)) return name;
  }
  return 'Other';
}

String formatNumber(double v) {
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  final s = v.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String formatDate(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}
