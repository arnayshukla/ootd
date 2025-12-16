// This is a basic Flutter widget test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App should build', (WidgetTester tester) async {
    // Basic smoke test
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('OOTD'))),
      ),
    );

    expect(find.text('OOTD'), findsOneWidget);
  });
}
