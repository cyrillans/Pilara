import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/deposit_screen.dart';

void main() {
  testWidgets('adding a material does not overflow a phone-width layout',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('id'),
        supportedLocales: [Locale('id'), Locale('en')],
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: DepositScreen(),
      ),
    );
    expect(
      find.textContaining('3 kg kertas campuran × 3,990617 kg CO₂e/kg'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tambah material'));
    await tester.pumpAndSettle();

    final renderingErrors = <String>[];
    Object? error;
    while ((error = tester.takeException()) != null) {
      renderingErrors.add(error.toString());
    }

    expect(find.text('Plastik campuran'), findsOneWidget);
    expect(renderingErrors, isEmpty);
  });
}
