import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/signup_screen.dart';
import 'package:pilara/screens/signin_screen.dart';

void main() {
  testWidgets('sign-in screen renders its welcome heading', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SignInScreen()),
    );

    expect(find.text('Selamat Datang Kembali'), findsOneWidget);
  });

  testWidgets('sign-in screen fits a narrow device width', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: SignInScreen()),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('sign-up rejects passwords shorter than backend minimum',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SignUpScreen()),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Pilara User');
    await tester.enterText(fields.at(1), 'user@example.com');
    await tester.enterText(fields.at(2), '1234567');
    await tester.enterText(fields.at(3), '1234567');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Password minimal 8 karakter'), findsOneWidget);
  });
}
