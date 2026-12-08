import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

/// A lab test a medicine is known to affect, e.g. metformin -> vitamin B12.
class MedicineTest {
  final String key;
  final String note;
  const MedicineTest(this.key, this.note);
}

/// Plain-language facts about one medicine, from the bundled guide
/// (assets/medicines.json).
class Medicine {
  final String name;
  final List<String> aliases;
  final String drugClass;
  final String uses;
  final String howToTake;
  final List<String> sideEffects;
  final List<String> getHelp;
  final List<String> cautions;
  final List<MedicineTest> tests;

  const Medicine({
    required this.name,
    required this.aliases,
    required this.drugClass,
    required this.uses,
    required this.howToTake,
    required this.sideEffects,
    required this.getHelp,
    required this.cautions,
    required this.tests,
  });

  factory Medicine.fromJson(Map<String, dynamic> j) {
    List<String> strs(String k) => [for (final x in (j[k] as List? ?? const [])) x as String];
    return Medicine(
      name: j['name'] as String,
      aliases: strs('aliases'),
      drugClass: j['drugClass'] as String? ?? '',
      uses: j['uses'] as String? ?? '',
      howToTake: j['howToTake'] as String? ?? '',
      sideEffects: strs('sideEffects'),
      getHelp: strs('getHelp'),
      cautions: strs('cautions'),
      tests: [
        for (final t in (j['tests'] as List? ?? const []))
          MedicineTest((t as Map)['key'] as String, t['note'] as String),
      ],
    );
  }
}

/// One section of an official drug label ("Indications and usage", ...).
class LabelSection {
  final String title;
  final String text;
  const LabelSection(this.title, this.text);
}

/// A drug label from the US FDA's openFDA service.
class FdaLabel {
  final String genericName;
  final String brandNames;
  final List<LabelSection> sections;
  const FdaLabel(this.genericName, this.brandNames, this.sections);
}

class MedicineService {
  static const _fdaUrl = 'https://api.fda.gov/drug/label.json';

  /// Label fields shown to the user, in reading order.
  static const _fields = [
    ('boxed_warning', 'Most important warning'),
    ('indications_and_usage', 'What it is used for'),
    ('dosage_and_administration', 'How it is taken'),
    ('contraindications', 'Who should not take it'),
    ('warnings_and_cautions', 'Warnings'),
    ('warnings', 'Warnings'),
    ('adverse_reactions', 'Side effects'),
    ('drug_interactions', 'Interactions with other medicines'),
    ('pregnancy', 'Pregnancy'),
    ('overdosage', 'Overdose'),
  ];

  final http.Client _http;
  List<Medicine>? _all;
  String? _json;

  MedicineService({http.Client? client, String? json}) : _http = client ?? http.Client(), _json = json; // ignore: prefer_initializing_formals

  Future<List<Medicine>> all() async {
    if (_all != null) return _all!;
    final s = _json ?? await rootBundle.loadString('assets/medicines.json');
    _json = null;
    final j = jsonDecode(s) as Map<String, dynamic>;
    return _all = [for (final m in j['medicines'] as List) Medicine.fromJson(m as Map<String, dynamic>)];
  }

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// Matches names and brand names; best matches first.
  Future<List<Medicine>> search(String query) async {
    final meds = await all();
    final q = _norm(query);
    if (q.isEmpty) return meds;
    final scored = <(int, Medicine)>[];
    for (final m in meds) {
      var best = 0;
      for (final n in [m.name, ...m.aliases]) {
        final s = _norm(n);
        final score = s == q
            ? 4
            : s.startsWith(q)
                ? 3
                : s.split(' ').any((w) => w.startsWith(q))
                    ? 2
                    : s.contains(q)
                        ? 1
                        : 0;
        if (score > best) best = score;
      }
      if (best > 0) scored.add((best, m));
    }
    scored.sort((a, b) => b.$1 != a.$1 ? b.$1.compareTo(a.$1) : a.$2.name.compareTo(b.$2.name));
    return [for (final s in scored) s.$2];
  }

  /// Medicines in the guide known to affect a lab test.
  Future<List<(Medicine, String)>> affecting(String testKey) async => [
        for (final m in await all())
          for (final t in m.tests)
            if (t.key == testKey) (m, t.note),
      ];

  /// Tries each name in turn (the generic name first, then other names such
  /// as "acetaminophen" for paracetamol) until the US database has a label.
  Future<FdaLabel?> fdaLabelAny(List<String> names) async {
    for (final n in names.take(4)) {
      final l = await fdaLabel(n);
      if (l != null) return l;
    }
    return null;
  }

  /// Looks the medicine up in the official US label database. Only the
  /// medicine name is sent. Returns null when nothing matches.
  Future<FdaLabel?> fdaLabel(String name) async {
    final term = name.trim().replaceAll('"', '');
    if (term.isEmpty) return null;
    final uri = Uri.parse(_fdaUrl).replace(queryParameters: {
      'search': 'openfda.generic_name:"$term" openfda.brand_name:"$term"',
      'limit': '10',
    });
    final res = await _http.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode == 404) return null; // openFDA's "no matches"
    if (res.statusCode != 200) throw Exception('openFDA returned ${res.statusCode}');
    final results = ((jsonDecode(res.body) as Map)['results'] as List? ?? const []).cast<Map<String, dynamic>>();
    if (results.isEmpty) return null;

    // Prefer single-ingredient products whose name matches what was asked.
    int rank(Map<String, dynamic> r) {
      final fda = (r['openfda'] as Map?) ?? const {};
      final generic = ((fda['generic_name'] as List?)?.first as String? ?? '').toLowerCase();
      final brand = ((fda['brand_name'] as List?)?.first as String? ?? '').toLowerCase();
      final t = term.toLowerCase();
      var score = 0;
      if (!generic.contains(' and ') && !generic.contains(',')) score += 4;
      if (generic.startsWith(t) || brand == t) score += 2;
      if (r['indications_and_usage'] != null) score += 1;
      return score;
    }

    results.sort((a, b) => rank(b).compareTo(rank(a)));
    final best = results.first;
    final fda = (best['openfda'] as Map?) ?? const {};
    final seen = <String>{};
    final sections = <LabelSection>[];
    for (final (field, title) in _fields) {
      final v = best[field];
      if (v is! List || v.isEmpty || !seen.add(title)) continue;
      final text = _clean(v.join('\n'), field);
      if (text.isNotEmpty) sections.add(LabelSection(title, text));
    }
    String first(String k) => ((fda[k] as List?)?.first as String?) ?? '';
    return FdaLabel(_titleCase(first('generic_name').isEmpty ? term : first('generic_name')),
        (fda['brand_name'] as List? ?? const []).cast<String>().map(_titleCase).toSet().take(4).join(', '), sections);
  }

  /// Label text starts with a heading like "1 INDICATIONS AND USAGE"; drop it,
  /// tidy whitespace and keep the first ~1200 characters at a sentence end.
  static String _clean(String s, String field) {
    var t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    final heading = field.replaceAll('_', ' ').toUpperCase();
    t = t.replaceFirst(RegExp('^(\\d+(\\.\\d+)?\\s*)?${RegExp.escape(heading)}( AND PRECAUTIONS)?\\s*:?\\s*', caseSensitive: false), '');
    t = t.replaceFirst(RegExp(r'^WARNING:?\s*', caseSensitive: false), '');
    const max = 1200;
    if (t.length > max) {
      final cut = t.lastIndexOf('. ', max);
      t = '${t.substring(0, cut > 400 ? cut + 1 : max)} …';
    }
    return t;
  }

  static String _titleCase(String s) => s
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}
