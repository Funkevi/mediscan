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
}
