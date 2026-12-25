import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/features/help/presentation/support_screen.dart';

void main() {
  testWidgets(
      'no upstream-brand rows: no email/rating/other-app card, no docs/ordering',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: SupportScreen()),
    ));
    expect(find.text('Chat on WhatsApp'), findsOneWidget);
    expect(find.byKey(const ValueKey('support-email')), findsNothing);
    expect(find.textContaining('rebuzzpos'), findsNothing);
    expect(find.textContaining('RebuzzPOS'), findsNothing);
    expect(find.text('Rate Open POS'), findsNothing);
    expect(find.text('Documentation'), findsNothing);
    expect(find.text('Ordering App'), findsNothing);
  });

  testWidgets('Open-source licences row opens the licence page',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: SupportScreen()),
    ));
    await tester.tap(find.text('Open-source licences'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
