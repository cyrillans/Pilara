import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/riwayat_screen.dart';

void main() {
  testWidgets('activity calendar has no vertical overflow on phone width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final renderingErrors = <String>[];
    void collectRenderingErrors() {
      Object? error;
      while ((error = tester.takeException()) != null) {
        renderingErrors.add(error.toString());
      }
    }

    await tester.pumpWidget(
      const MaterialApp(home: RiwayatScreen()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    collectRenderingErrors();
    expect(find.text('Total Poin Bulan Ini'), findsOneWidget);
    expect(find.text('Terus kumpulkan poinmu!'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pump();
    collectRenderingErrors();

    expect(renderingErrors, isEmpty);
  });
}
