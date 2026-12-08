import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediscan/main.dart';
import 'package:mediscan/services/app_state.dart';
import 'package:mediscan/services/reference_db.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('pasting report text shows flagged results and saves to history', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final refs = ReferenceDb.fromJsonString(File('assets/reference_ranges.json').readAsStringSync());
    final state = await AppState.create(refs: refs);
    await tester.binding.setSurfaceSize(const Size(420, 900));

    await tester.pumpWidget(MediScanApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('health reports'), findsOneWidget);

    // Centre the button so it is clear of the floating navigation dock.
    await Scrollable.ensureVisible(tester.element(find.text('or paste report text')), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.text('or paste report text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Haemoglobin 10.1 g/dL 13 - 17\nFasting glucose 88 mg/dL');
    await tester.tap(find.text('Analyse'));
    await tester.pumpAndSettle();

    expect(find.text('Health snapshot'), findsOneWidget);
    expect(find.text('2 tests'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Normal'), findsOneWidget);

    await tester.tap(find.text('Save report'));
    await tester.pumpAndSettle();

    expect(state.reports, hasLength(1));
    expect(find.text('My reports'), findsOneWidget); // now on the Reports tab
    expect(find.text('Lab report'), findsOneWidget);
  });
}
