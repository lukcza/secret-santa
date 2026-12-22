import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secret_santa/features/groups/presentation/widgets/invite_card.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(12), child: child),
  ),
);

void main() {
  testWidgets(
    'organizator starej grupy bez kodu widzi „Generate invite code"',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(InviteCard(inviteCode: '', onGenerate: () => taps++)),
      );
      expect(find.text('Generate invite code'), findsOneWidget);
      await tester.tap(find.text('Generate invite code'));
      expect(taps, 1);
    },
  );

  testWidgets('nie-organizator bez kodu nie widzi żadnej akcji', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const InviteCard(inviteCode: '')));
    expect(find.text('Generate invite code'), findsNothing);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });

  testWidgets(
    'organizator z kodem widzi kod, odświeżenie i mieści się na wąskim ekranie',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      await tester.pumpWidget(
        _wrap(InviteCard(inviteCode: 'ABCDEFGH2345', onGenerate: () => taps++)),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      expect(taps, 1);
    },
  );

  testWidgets('nie-organizator z kodem nie widzi odświeżenia', (tester) async {
    await tester.pumpWidget(
      _wrap(const InviteCard(inviteCode: 'ABCDEFGH2345')),
    );
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });
}
