import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediscan/services/medicine_service.dart';

void main() {
  final json = File('assets/medicines.json').readAsStringSync();

  test('finds medicines by generic or brand name', () async {
    final s = MedicineService(json: json);
    expect((await s.search('dolo')).first.name, 'Paracetamol');
    expect((await s.search('Tylenol')).first.name, 'Paracetamol');
    expect((await s.search('metformin')).first.name, 'Metformin');
    expect((await s.search('zzzz')), isEmpty);
    expect((await s.search('')).length, greaterThan(40));
  });

  test('every lab test a medicine mentions is a known analyte', () async {
    final s = MedicineService(json: json);
    final ranges = File('assets/reference_ranges.json').readAsStringSync();
    for (final m in await s.all()) {
      expect(m.uses, isNotEmpty, reason: m.name);
      expect(m.getHelp, isNotEmpty, reason: m.name);
      for (final t in m.tests) {
        expect(ranges.contains('"${t.key}"'), isTrue, reason: '${m.name}: ${t.key}');
      }
    }
  });

  test('lists medicines that affect a lab result', () async {
    final names = [for (final (m, _) in await MedicineService(json: json).affecting('vitamin_b12')) m.name];
    expect(names, containsAll(['Metformin', 'Omeprazole']));
  });
}
