import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediscan/models/models.dart';
import 'package:mediscan/services/explainer.dart';
import 'package:mediscan/services/reference_db.dart';
import 'package:mediscan/services/report_parser.dart';

void main() {
  final db = ReferenceDb.fromJsonString(File('assets/reference_ranges.json').readAsStringSync());
  final parser = ReportParser(db.analytes);

  LabResult get(List<LabResult> rs, String key) => rs.firstWhere((r) => r.key == key);

  test('parses a typical CBC + biochemistry report', () {
    const text = '''
CITY DIAGNOSTICS            Patient: A. Kumar   Age: 34Y
COMPLETE BLOOD COUNT
Haemoglobin (Hb)            11.2     g/dL       13.0 - 17.0
Total Leucocyte Count (TLC) 7,800    /cumm      4000 - 11000
Platelet Count              1,50,000 /cumm      150000 - 410000
RBC Count                   4.1      mill/cumm  4.5 - 5.5
BIOCHEMISTRY
Glucose Fasting (FBS)       126      mg/dL      70 - 100
HbA1c                       6.8      %          4.0 - 5.6
Total Cholesterol           232      mg/dL      < 200
HDL Cholesterol             38       mg/dL      > 40
LDL/HDL Ratio               4.1
Vitamin D (25-OH)           18.5     ng/mL      30 - 100
''';
    final rs = parser.parse(text);

    final hb = get(rs, 'hemoglobin');
    expect(hb.value, 11.2);
    expect(hb.low, 13.0);
    expect(hb.rangeFromReport, isTrue);
    expect(hb.status, ResultStatus.low);

    final wbc = get(rs, 'wbc');
    expect(wbc.value, 7.8); // converted from /cumm
    expect(wbc.status, ResultStatus.normal);

    final plt = get(rs, 'platelets');
    expect(plt.value, 150.0);
    expect(plt.status, ResultStatus.normal);

    expect(get(rs, 'glucose_fasting').status, ResultStatus.high);
    expect(get(rs, 'hba1c').value, 6.8); // not confused with "hb"
    expect(get(rs, 'hemoglobin').value, 11.2);
    final chol = get(rs, 'cholesterol_total');
    expect(chol.high, 200);
    expect(chol.low, isNull);
    expect(chol.status, ResultStatus.high);
    expect(get(rs, 'hdl').status, ResultStatus.low);
    expect(get(rs, 'hdl').value, 38); // ratio line ignored
    expect(get(rs, 'vitamin_d').value, 18.5); // "(25-OH)" ignored
    expect(rs.where((r) => r.key == 'cholesterol_total').length, 1);
  });

  test('converts SI units', () {
    final rs = parser.parse('''
Fasting glucose 5.2 mmol/L
Creatinine 88.4 umol/L
Hemoglobin 135 g/L
''');
    expect(get(rs, 'glucose_fasting').value, closeTo(93.6, 0.01));
    expect(get(rs, 'creatinine').value, closeTo(1.0, 0.01));
    expect(get(rs, 'hemoglobin').value, 13.5);
  });

  test('falls back to default range when none is printed', () {
    final rs = parser.parse('TSH 6.2 mIU/L');
    final tsh = get(rs, 'tsh');
    expect(tsh.rangeFromReport, isFalse);
    expect(tsh.high, 4.0);
    expect(tsh.status, ResultStatus.high);
  });

  test('restores decimal points that OCR dropped', () {
    // Real tesseract.js output for a report whose small "." glyphs were lost.
    final rs = parser.parse('''
Haemoglobin          10.8     g/dL     13.0-17.0
HbA1c                71       %        40-56
Serum Creatinine     0.9      mg/dL    06-13
TSH                  24       mlU/L    04-40
Vitamin D            16.2     ng/mL    30-100
''');
    final a1c = get(rs, 'hba1c');
    expect(a1c.value, 7.1);
    expect((a1c.low, a1c.high), (4.0, 5.6));
    expect(a1c.status, ResultStatus.high);
    expect(a1c.decimalCorrected, isTrue);

    final creat = get(rs, 'creatinine');
    expect(creat.value, 0.9);
    expect((creat.low, creat.high), (0.6, 1.3));
    expect(creat.status, ResultStatus.normal);
    expect(creat.decimalCorrected, isTrue);

    final tsh = get(rs, 'tsh');
    expect(tsh.value, 2.4);
    expect((tsh.low, tsh.high), (0.4, 4.0));
    expect(tsh.status, ResultStatus.normal);

    // Lines that read correctly are left alone.
    expect(get(rs, 'hemoglobin').decimalCorrected, isFalse);
    expect(get(rs, 'vitamin_d').value, 16.2);
    expect(get(rs, 'vitamin_d').decimalCorrected, isFalse);
  });

  test('does not "fix" genuinely abnormal values when the line read cleanly', () {
    final rs = parser.parse('TSH  24  mIU/L  0.4 - 4.0\nGlucose Fasting  310  mg/dL  70 - 100');
    expect(get(rs, 'tsh').value, 24);
    expect(get(rs, 'tsh').decimalCorrected, isFalse);
    expect(get(rs, 'glucose_fasting').value, 310);
  });

  // OCR output of a real CBC table (Wikimedia Commons "Example of a
  // Complete Blood Count"), SI units, with decimals lost in some ranges.
  test('reads a full SI-unit CBC', () {
    const text = '''
Complete Blood Count
Analyte Result Normal range
Red cell count 5.5 x 1012/L 45-57
White cell count 9.8 x 109/L 4.0-10.0
Hemoglobin 123g/L 133-167
Hematocrit 0.42 0.35-0.53
Mcv 76fL 77-98
MCH 22.4pg 26-33
MCHC 293pg/L 330-370
RDW 14.5% 10.3-15.3
''';
    final rs = parser.parse(text);
    expect(rs.map((r) => r.key).toSet(),
        {'rbc', 'wbc', 'hemoglobin', 'hematocrit', 'mcv', 'mch', 'mchc', 'rdw'});
    expect(get(rs, 'rbc').value, 5.5);
    expect(get(rs, 'rbc').low, 4.5);
    expect(get(rs, 'wbc').value, 9.8);
    expect(get(rs, 'hemoglobin').value, 12.3);
    expect(get(rs, 'hemoglobin').status, ResultStatus.low);
    expect(get(rs, 'hematocrit').value, 42);
    expect(get(rs, 'hematocrit').low, 35);
    expect(get(rs, 'mch').status, ResultStatus.low);
    expect(get(rs, 'mchc').value, 29.3);
    expect(get(rs, 'mchc').status, ResultStatus.low);
    expect(get(rs, 'rdw').status, ResultStatus.normal);
  });

  // Two-column layout (Wikimedia Commons CBC from a CML patient).
  test('reads two tests on one line and keeps platelets in 10^9/L', () {
    const text = '''
White cell count ~~ 98.8 x 109L Neutrophils 48%
Hemoglobin 116 g/L. Lymphocytes 3%
Hematocrit 0.349 L/L Monocytes 4%
MCV 89.0 fL Eosinophils 3%
Platelet count 1070 x 109/L  Basophils 21%
Band neutrophils 8%
''';
    final rs = parser.parse(text);
    expect(get(rs, 'wbc').value, 98.8);
    expect(get(rs, 'wbc').status, ResultStatus.high);
    expect(get(rs, 'platelets').value, 1070);
    expect(get(rs, 'platelets').status, ResultStatus.high);
    expect(get(rs, 'neutrophils').value, 48);
    expect(get(rs, 'lymphocytes').status, ResultStatus.low);
    expect(get(rs, 'basophils').value, 21);
    expect(get(rs, 'hematocrit').value, 34.9);
    expect(rs.where((r) => r.key == 'neutrophils').length, 1);
  });

  test('does not mistake look-alike tests', () {
    final rs = parser.parse('Non-HDL Cholesterol 160 mg/dL\nAbsolute Neutrophil Count 4.2\n'
        'UIBC 250 ug/dL\nPlatelet count 2.5 lakh/cumm\nTotal Bilirubin 17 umol/L');
    expect(rs.any((r) => r.key == 'hdl'), isFalse);
    expect(rs.any((r) => r.key == 'neutrophils'), isFalse);
    expect(rs.any((r) => r.key == 'iron'), isFalse);
    expect(get(rs, 'platelets').value, 250);
    expect(get(rs, 'bilirubin_total').value, closeTo(0.99, 0.01));
  });

  // Lines from a real lab PDF (Wikimedia Commons "BLOOD REPORT.pdf").
  test('reads wrapped rows and skips explanations in a PDF', () {
    const text = '''
Test Name                Result            Unit        Bio. Ref. Interval      Method
Vitamin D (25-OH)
                         24.7              ng/ml       Deficiency:< 20,        CLIA
Glucose - Fasting        81                        mg/dL  70-100              Hexokinase
Estimated average glucose (eAG)  85.32                 mg/dL
Urinary Creatinine                    75.70    mg/dL            < 30
integrated values for blood glucose over the preceding 8-12 weeks and is not affected by daily glucose
TSH levels are subject to circadian variation, reaching peak levels between 2 - 4.a.m. and at a minimum between 6-10 pm
Vitamin D is converted to the active hormone 1,25-(OH)2-vitamin D (Calcitriol) through two hydroxylation reactions. The
''';
    final rs = parser.parse(text);
    expect(rs.map((r) => r.key).toSet(), {'vitamin_d', 'glucose_fasting'});
    expect(get(rs, 'vitamin_d').value, 24.7);
    expect(get(rs, 'vitamin_d').status, ResultStatus.low);
    expect(get(rs, 'glucose_fasting').value, 81);
  });

  test('every test in the table has a display group', () {
    for (final a in db.analytes) {
      expect(categoryOf(a.key), isNot('Other'), reason: a.key);
    }
  });

  test('ignores lines without a value and unknown tests', () {
    expect(parser.parse('Haemoglobin\nSomething else 12\nPatient ID 4471'), isEmpty);
  });

  test('explainer summarises abnormal values', () {
    final ex = Explainer(db.analytes);
    final rs = parser.parse('Haemoglobin 10 g/dL\nGlucose 90 mg/dL');
    expect(ex.summarise(rs), contains('Haemoglobin is low'));
    expect(ex.explain(get(rs, 'glucose_fasting')), contains('within the usual range'));
  });

  test('report round-trips through JSON', () {
    final rs = parser.parse('Haemoglobin 10 g/dL 13 - 17');
    final r = Report(id: '1', title: 't', takenAt: DateTime(2026, 1, 2), results: rs);
    final back = Report.fromJson(r.toJson());
    expect(back.results.single.low, 13);
    expect(back.results.single.rangeFromReport, isTrue);
    expect(back.abnormalCount, 1);
  });
}
