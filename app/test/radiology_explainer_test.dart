import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediscan/services/radiology_explainer.dart';

void main() {
  final ex = RadiologyExplainer.fromJsonString(File('assets/radiology_terms.json').readAsStringSync());

  test('chest X-ray: ruled-out findings are not flagged', () {
    final r = ex.explain('CHEST X-RAY PA VIEW\nFindings: Mild cardiomegaly. Small left pleural effusion. '
        'No pneumothorax. No focal consolidation.\n\nIMPRESSION: Cardiomegaly with small left effusion.');
    expect(r.modality, 'X-ray');
    expect(r.bodyPart, 'Chest');
    expect(r.impression, contains('Cardiomegaly'));
    final present = r.present.map((h) => h.term.term).toSet();
    expect(present, containsAll(['Cardiomegaly', 'Pleural effusion']));
    expect(present, isNot(contains('Pneumothorax')));
    expect(r.ruledOut.map((h) => h.term.term), containsAll(['Pneumothorax', 'Consolidation']));
    expect(r.hasUrgent, isFalse);
  });

  test('MRI spine with urgent finding', () {
    final r = ex.explain('MRI LUMBAR SPINE: L4-L5 disc herniation with severe canal stenosis and cauda equina compression.');
    expect(r.modality, 'MRI');
    expect(r.bodyPart, 'Spine');
    expect(r.hasUrgent, isTrue);
    expect(r.at(TermLevel.urgent).map((h) => h.term.term), contains('Cord compression'));
  });

  test('"no X but Y" keeps Y', () {
    final r = ex.explain('CT brain: No haemorrhage but an acute infarct is seen in the left MCA territory.');
    expect(r.present.map((h) => h.term.term), contains('Infarct'));
    expect(r.ruledOut.map((h) => h.term.term), contains('Haemorrhage'));
  });

  // The cases below come from testing real published reports (Indiana
  // University chest X-ray collection and MTSamples).
  test('one "no" covers a whole list of findings', () {
    final r = ex.explain('The heart is normal size. There is no focal air space opacity, pleural effusion, or pneumothorax. '
        'The osseous structures are intact with degenerative changes in thoracic spine.');
    expect(r.hasUrgent, isFalse);
    expect(r.ruledOut.map((h) => h.term.term), containsAll(['Pneumothorax', 'Pleural effusion', 'Opacity']));
    expect(r.bodyPart, 'Chest');
  });

  test('"no change" does not rule a finding out', () {
    final r = ex.explain('CHEST X-RAY: No change in the moderate right pleural effusion.');
    expect(r.present.map((h) => h.term.term), contains('Pleural effusion'));
  });

  test('history and technique sections are not findings', () {
    final r = ex.explain('EXAM:\nCT of chest with contrast.\nHISTORY:\nAbnormal chest x-ray, consolidation versus mass.\n'
        'FINDINGS:\nPatchy air-space opacities in the right upper lobe.\nIMPRESSION:\nOpacities compatible with pneumonia.');
    expect(r.modality, 'CT');
    final present = r.present.map((h) => h.term.term);
    expect(present, isNot(contains('Mass')));
    expect(present, containsAll(['Opacity', 'Pneumonia']));
    expect(r.impression, 'Opacities compatible with pneumonia.');
    // Same report written on one line.
    final one = ex.explain('History: ?mass. Findings: Clear lungs.');
    expect(one.present.map((h) => h.term.term), isNot(contains('Mass')));
  });

  test('the scan named first wins, not a later comparison', () {
    final r = ex.explain('EXAM:\nTwo views of the soft tissues of the neck.\nTECHNIQUE:\nNo prior radiographs. '
        'An ultrasound of the neck was performed the same day.\nFINDINGS:\nPatent airway.');
    expect(r.modality, 'X-ray');
    expect(r.bodyPart, 'Neck and thyroid');
  });

  test('peritoneal cavity is not tuberculosis; mild congestion is not urgent', () {
    final r = ex.explain('CT abdomen: punctate foci of air within the peritoneal cavity. '
        'This may represent a minimal amount of pulmonary vascular congestion.');
    expect(r.present.map((h) => h.term.term), isNot(contains('Tuberculosis')));
    expect(r.hasUrgent, isFalse);
    expect(r.at(TermLevel.discuss).map((h) => h.term.term), contains('Vascular congestion'));
  });

  test('pregnancy, scrotal and wrist reports', () {
    expect(ex.explain('OB ultrasound: single live intrauterine pregnancy, mild oligohydramnios.').bodyPart, 'Pregnancy');
    expect(ex.explain('Scrotal ultrasound: trace bilateral hydroceles.').present.map((h) => h.term.term),
        contains('Hydrocele'));
    expect(ex.explain('MRI wrist: partial tear of the scapholunate ligament.').present.map((h) => h.term.term),
        contains('Ligament or tendon tear'));
  });
}
