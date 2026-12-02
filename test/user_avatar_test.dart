import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/widgets/user_avatar.dart';

void main() {
  testWidgets('avatar updates when the account photo changes', (tester) async {
    final firstPhoto = (await rootBundle.load('assets/images/organik.jpg'))
        .buffer
        .asUint8List();
    final secondPhoto = (await rootBundle.load('assets/images/anorganik.jpg'))
        .buffer
        .asUint8List();

    await tester.pumpWidget(_avatarApp(firstPhoto));
    expect(_imageBytes(tester), firstPhoto);

    await tester.pumpWidget(_avatarApp(secondPhoto));
    expect(_imageBytes(tester), secondPhoto);
  });
}

Widget _avatarApp(List<int> imageBytes) => MaterialApp(
      home: SizedBox(
        width: 48,
        height: 48,
        child: UserAvatar(
          avatarUrl: 'data:image/jpeg;base64,${base64Encode(imageBytes)}',
        ),
      ),
    );

List<int> _imageBytes(WidgetTester tester) =>
    (tester.widget<Image>(find.byType(Image)).image as MemoryImage).bytes;
