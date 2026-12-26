import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sleeply/theme/sleeply_theme.dart';
import 'package:sleeply/widgets/sleeply_button.dart';
import 'package:sleeply/widgets/sleeply_mascot.dart';

void main() {
  testWidgets('Sleeply UI components render cleanly', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: SleeplyTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              const SleeplyMascot(size: 72),
              SleeplyPillButton(
                label: 'Sleep Lock',
                onPressed: () => tapped = true,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Sleep Lock'), findsOneWidget);
    await tester.tap(find.text('Sleep Lock'));
    await tester.pump();
    expect(tapped, isTrue);
  });
}
