import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/app_version.dart';
import 'package:pos_app/core/whats_new/release_notes.dart';
import 'package:pos_app/features/help/presentation/support_screen.dart';
import 'package:pos_app/features/usage/usage_constants.dart';
import 'package:pos_app/l10n/pos_locale.dart';

void main() {
  testWidgets(
      'rows: WhatsApp, feedback, What is new (when a note exists), licences; '
      'no upstream email / rating / other-app card', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: SupportScreen()),
    ));

    final expected = [
      kFeedbackSupportRowTitle,
      if (currentReleaseNote(kAppVersion) != null) posStrings.whatSNew791,
      posStrings.openSourceLicences,
    ];
    final titles = [
      for (final t in tester.widgetList<ListTile>(find.byType(ListTile)))
        (t.title! as Text).data!,
    ];
    expect(titles, expected);
    expect(find.text('Documentation'), findsNothing);
    expect(find.text('Ordering App'), findsNothing);
    expect(find.text('Report a Bug'), findsNothing);
    expect(find.text('Request a Feature'), findsNothing);
    expect(find.byKey(const ValueKey('support-whatsapp')), findsOneWidget);
    expect(find.text('Chat on WhatsApp'), findsOneWidget);
    expect(find.byKey(const ValueKey('support-email')), findsNothing);
    expect(find.textContaining('rebuzzpos'), findsNothing);
    expect(find.text('Rate Open POS'), findsNothing);
    expect(find.byKey(const ValueKey('support-offline-first-line')),
        findsOneWidget);
    final w = tester.getRect(find.byKey(const ValueKey('support-whatsapp')));
    expect(w.height, greaterThanOrEqualTo(56));
  });
}
