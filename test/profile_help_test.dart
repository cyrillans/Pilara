import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/profile_screen.dart';

void main() {
  testWidgets('profile help center opens an expandable FAQ', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        home: ProfileScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Help Center'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Help Center').first);
    await tester.pumpAndSettle();

    const question = 'Why does the Google account picker not appear?';
    const answer =
        'If you are already signed in on this device, Pilara may reuse the saved Google session without showing the account picker. To switch accounts, sign out of Pilara first, then sign in again with the desired account. Sign-in requires an internet connection.';

    expect(find.text(question), findsOneWidget);
    await tester.tap(find.text(question));
    await tester.pumpAndSettle();
    expect(find.text(answer), findsOneWidget);
  });
}
