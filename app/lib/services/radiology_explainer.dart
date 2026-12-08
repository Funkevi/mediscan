import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// How much a radiology term matters, from most to least pressing.
enum TermLevel { urgent, discuss, watch, normal }

TermLevel _level(String s) => switch (s) {
      'urgent' => TermLevel.urgent,
      'discuss' => TermLevel.discuss,
      'watch' => TermLevel.watch,
      _ => TermLevel.normal,
    };

class RadiologyTerm {
  final String term;
  final List<String> aliases;
  final String plain;
  final TermLevel level;
  final String area;
  const RadiologyTerm(this.term, this.aliases, this.plain, this.level, this.area);
}

/// One glossary term found in the report.
class TermHit {
  final RadiologyTerm term;
  final String matched;
  final String sentence;

  /// True when the sentence rules it out ("No pneumothorax").
  final bool negated;
  const TermHit(this.term, this.matched, this.sentence, this.negated);
}

class RadiologyReport {
  final String modality; // X-ray, CT, MRI, Ultrasound, Scan
  final String? bodyPart;
  final String? impression;
  final List<TermHit> hits;
  const RadiologyReport({required this.modality, this.bodyPart, this.impression, required this.hits});

  List<TermHit> get present => hits.where((h) => !h.negated).toList();
  List<TermHit> get ruledOut => hits.where((h) => h.negated).toList();
  List<TermHit> at(TermLevel l) => present.where((h) => h.term.level == l).toList();
  bool get hasUrgent => at(TermLevel.urgent).isNotEmpty;
}

/// Explains a radiologist's written report (any body part, X-ray/CT/MRI/
/// ultrasound) with an offline glossary. It does not read images.
class RadiologyExplainer {
  final List<RadiologyTerm> terms;
  late final List<(String, RadiologyTerm)> _phrases;

  RadiologyExplainer(this.terms) {
    _phrases = [
      for (final t in terms)
        for (final a in {t.term.toLowerCase(), ...t.aliases.map((e) => e.toLowerCase())}) (a, t),
    ]..sort((a, b) => b.$1.length.compareTo(a.$1.length)); // longest phrase wins
  }

  static RadiologyExplainer fromJsonString(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    return RadiologyExplainer([
      for (final t in j['terms'] as List)
        RadiologyTerm(
          t['term'] as String,
          [for (final a in t['aliases'] as List) a as String],
          t['plain'] as String,
          _level(t['level'] as String),
          t['area'] as String? ?? 'general',
        ),
    ]);
  }

  static Future<RadiologyExplainer> load() async =>
      fromJsonString(await rootBundle.loadString('assets/radiology_terms.json'));

  static final _negation = RegExp(
      r'\b(no|not|without|negative for|free of|absence of|absent|rules? out|ruled out|no evidence of|'
      r'no signs? of|no features of|no definite|no obvious|no significant|nor|resolved)\b');
  // A negation stops reaching forward at these: "No effusion but there is
  // consolidation", "No pneumothorax. There is a small effusion".
  static final _contrast = RegExp(r'\b(but|however|although|except|apart from|there is|there are|which|whereas)\b');

  // "No change in the effusion" and "no interval change" mean the finding is
  // still there, not that it is ruled out.
  static final _noChange = RegExp(r'^\s*(?:(?:significant|interval|appreciable)\s+)*change');

  /// Words a single "no" can reach over, enough for lists such as
  /// "no focal air space opacity, pleural effusion, or pneumothorax".
  static const _negationReach = 14;

  static const _modalities = [
    ('MRI', r'\bmri\b|\bmra\b|magnetic resonance|\bt1\b|\bt2\b|\bflair\b|\bstir\b'),
    ('CT', r'\bct\b|\bcect\b|\bhrct\b|\bcta\b|computed tomography|\bcat scan'),
    ('Ultrasound', r'ultrasound|ultrasonography|\busg\b|sonograph|doppler|\becho(?:cardio)'),
    ('X-ray', r'x-ray|xray|x ray|radiograph|\bcxr\b|\b(?:pa|ap|frontal|lateral) views?\b|skiagram|\bfilm\b'),
  ];
  static const _parts = [
    ('Brain and head', r'brain|\bhead\b|skull|cranial|sinus|orbit'),
    ('Spine', r'spine|spinal|lumbar|cervical|thoracic spine|vertebra|\bl[1-5]\b|\bc[1-7]\b'),
    ('Chest', r'chest|lung|thorax|thoracic|pulmonary|cardiac|heart|cardiomediastinal'),
    ('Pregnancy', r'pregnan|fetal|fetus|gestation|obstetric|intrauterine|amniotic'),
    ('Abdomen and pelvis', r'abdomen|abdominal|pelvis|pelvic|liver|kidney|renal|gall|uterus|ovar|prostate|bladder|scrot|testi'),
    ('Teeth', r'dental|tooth|teeth|\bopg\b|orthopantomogram|panoramic'),
    ('Bones and joints', r'knee|\bhip\b|shoulder|wrist|ankle|elbow|\bhand\b|\bfoot\b|femur|tibia|fibula|radius|ulna|humerus|joint|bone|carpal|lunate|scaphoid'),
    ('Breast', r'breast|mammogra'),
    ('Neck and thyroid', r'thyroid|\bneck\b'),
  ];

  /// Sections that describe why the scan was done or how, not what it
  /// showed. Words there ("History: cough, ?mass") are not findings.
  static final _backgroundHeader = RegExp(
      r'^\s*(clinical (?:history|details|information|indication)s?|history|indications?|reason for (?:exam(?:ination)?|study|referral)|'
      r'comparisons?(?: exam(?:ination)?)?|technique|procedure|protocol|exam(?:ination)?|clinical notes?|cc|hx)\s*[:\-]',
      caseSensitive: false);
  static final _anyHeader = RegExp(r'^\s*[A-Za-z][A-Za-z /&()]{1,40}:');

  /// The section-aware text to search for findings: background sections removed.
  static String _findingsText(String text) {
    // Put every section header on its own line ("History: cough. Findings: ...").
    text = text.replaceAll(
        RegExp(
            r'(?<=\S)[ \t]+(?=(?:findings|impressions?|conclusions?|opinion|history|clinical history|indications?|technique|comparison|report)\s*:)',
            caseSensitive: false),
        '\n');
    final out = StringBuffer();
    var skipping = false;
    for (final line in text.split(RegExp(r'\r?\n'))) {
      if (_backgroundHeader.hasMatch(line)) {
        skipping = true;
        continue;
      }
      if (_anyHeader.hasMatch(line)) skipping = false;
      if (!skipping) out.writeln(line);
    }
    return out.toString();
  }

  RadiologyReport explain(String text) {
    final lower = text.toLowerCase();
    // The first thing named (usually the title or EXAM line) is what the
    // report is about; later mentions are often comparisons ("an ultrasound
    // was done the same day") or neighbouring organs.
    String find(List<(String, String)> table, String fallback) {
      var best = fallback;
      int? bestAt, bestLen;
      for (final (name, pattern) in table) {
        final m = RegExp(pattern).firstMatch(lower);
        if (m == null) continue;
        final len = m.end - m.start;
        if (bestAt == null || m.start < bestAt || (m.start == bestAt && len > bestLen!)) {
          best = name;
          bestAt = m.start;
          bestLen = len;
        }
      }
      return best;
    }

    final modality = find(_modalities, 'Scan');
    final part = find(_parts, '');

    final impMatch = RegExp(r'(?:^|\n)\s*(?:impressions?|conclusions?|opinion)\s*[:\-]\s*([\s\S]{3,600}?)(?:\n\s*\n|\n\s*[A-Z][A-Z /]{2,30}:|$)',
                caseSensitive: false)
            .firstMatch(text) ??
        RegExp(r'\b(?:impression|conclusion|opinion|summary)\s*[:\-]?\s*([\s\S]{3,600}?)(?:\n\s*\n|$)',
                caseSensitive: false)
            .firstMatch(text);
    final impression = impMatch?.group(1)?.trim();

    final hits = <TermHit>[];
    final seen = <String>{};
    final sentences = _findingsText(text)
        .replaceAll(RegExp(r'\s+'), ' ')
        .split(RegExp(r'(?<=[.;!?])\s+|\s(?=\d+\.\s)|\s-\s'))
        .where((s) => s.trim().isNotEmpty);
    for (final raw in sentences) {
      final s = raw.toLowerCase();
      final taken = List<bool>.filled(s.length, false);
      for (final (phrase, term) in _phrases) {
        for (final m in RegExp('(?<![a-z])${RegExp.escape(phrase)}(?![a-z])').allMatches(s)) {
          if (taken.sublist(m.start, m.end).any((x) => x)) continue;
          for (var i = m.start; i < m.end; i++) {
            taken[i] = true;
          }
          final before = s.substring(0, m.start);
          final neg = _negation.allMatches(before).lastOrNull;
          final between = neg == null ? '' : before.substring(neg.end);
          // "No X but there is Y": a contrast word after the negation ends its reach.
          final negated = neg != null &&
              !_noChange.hasMatch(between) &&
              !_contrast.hasMatch(between) &&
              RegExp(r'\S+').allMatches(between).length <= _negationReach &&
              term.level != TermLevel.normal;
          final key = '${term.term}|$negated';
          if (seen.add(key)) hits.add(TermHit(term, raw.substring(m.start, m.end), raw.trim(), negated));
        }
      }
    }
    // A finding that is both ruled out and present (e.g. in different sentences) counts as present.
    final presentTerms = {for (final h in hits) if (!h.negated) h.term.term};
    hits.removeWhere((h) => h.negated && presentTerms.contains(h.term.term));
    hits.sort((a, b) => a.term.level.index.compareTo(b.term.level.index));
    return RadiologyReport(modality: modality, bodyPart: part.isEmpty ? null : part, impression: impression, hits: hits);
  }
}
