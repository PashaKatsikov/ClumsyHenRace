import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clumsy_hen_race/core/theme.dart';

void main() {
  testWidgets('OutlinedGameText renders its label', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: OutlinedGameText('Clumsy Hen Race')),
        ),
      ),
    );

    // The outlined text draws the label twice (stroke + fill).
    expect(find.text('Clumsy Hen Race'), findsNWidgets(2));
  });
}
