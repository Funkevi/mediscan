import '../models/models.dart';

/// Offline, rule-based plain-language explanations.
///
/// This always works with no network. The optional AI summary from the
/// backend LLM is shown on top of it, never instead of it.
class Explainer {
  final Map<String, Analyte> _byKey;
  Explainer(List<Analyte> analytes) : _byKey = {for (final a in analytes) a.key: a};

  String explain(LabResult r) {
    final a = _byKey[r.key];
    final v = '${formatNumber(r.value)} ${r.unit}';
    final about = a?.about ?? '';
    switch (r.status) {
      case ResultStatus.normal:
        return '$about Your result of $v is within the usual range (${r.rangeLabel}).';
      case ResultStatus.low:
        return '$about Your result of $v is below the usual range (${r.rangeLabel}). ${a?.lowText ?? ''}'
            .trim();
      case ResultStatus.high:
        return '$about Your result of $v is above the usual range (${r.rangeLabel}). ${a?.highText ?? ''}'
            .trim();
    }
  }

  String summarise(List<LabResult> results) {
    if (results.isEmpty) {
      return 'No known test values were found. Try a sharper, well-lit photo, or paste the text.';
    }
    final abnormal = results.where((r) => r.isAbnormal).toList();
    if (abnormal.isEmpty) {
      return 'All ${results.length} values found are within the usual ranges.';
    }
    final parts = abnormal
        .map((r) => '${r.name} is ${r.status == ResultStatus.high ? 'high' : 'low'}')
        .join(', ');
    return '${abnormal.length} of ${results.length} values are outside the usual range: $parts. '
        'Discuss these with your doctor, who can read them alongside your history.';
  }
}
